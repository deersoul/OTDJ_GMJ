import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'app_start.dart';
import 'brand.dart';
import 'catalog.dart';
import 'category_filter.dart';
import 'components.dart';
import 'consent.dart';
import 'merchant_map.dart';
import 'location_access.dart';
import 'store_actions.dart';
import 'saved_places.dart';
import 'local_choices.dart';

void main() => runApp(const OntongApp());

class OntongApp extends StatelessWidget {
  const OntongApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: appName,
    debugShowCheckedModeBanner: false,
    locale: const Locale('ko'),
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    supportedLocales: const [Locale('ko')],
    theme: ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: brandPrimary,
        primary: brandPrimary,
        surface: brandPaper,
      ),
      scaffoldBackgroundColor: brandPaper,
      appBarTheme: const AppBarTheme(
        backgroundColor: brandPaper,
        foregroundColor: brandInk,
        centerTitle: false,
      ),
      chipTheme: ChipThemeData(
        shape: const StadiumBorder(),
        side: const BorderSide(color: Color(0xffdce4e8)),
        backgroundColor: Colors.white,
        selectedColor: brandInk,
        padding: const EdgeInsets.symmetric(horizontal: 4),
        labelStyle: const TextStyle(
          color: brandInk,
          fontWeight: FontWeight.w700,
          fontSize: 13,
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: brandPaper,
        showDragHandle: true,
      ),
      dividerColor: const Color(0xffdce4dc),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    home: AppStart(
      home: ConsentGate(
        builder: (location, manage) => Explorer(
          key: ValueKey(location),
          useLocation: location,
          manageConsent: manage,
        ),
      ),
    ),
  );
}

class Explorer extends StatefulWidget {
  final bool useLocation;
  final VoidCallback manageConsent;
  const Explorer({
    super.key,
    required this.useLocation,
    required this.manageConsent,
  });
  @override
  State<Explorer> createState() => _ExplorerState();
}

enum _Layout { split, expanded, list }

class _ExplorerState extends State<Explorer> with WidgetsBindingObserver {
  final mapKey = GlobalKey<MerchantMapState>();
  Entry? selected;
  String? selectedVersion;
  AreaResult? areaResult;
  bool streetLevel = false, loadingMore = false;
  Catalog? catalog;
  final prefs = SharedPreferencesAsync();
  Set<String> saved = {};
  List<String> recent = [];
  List<SavedRegion> regions = [];
  Set<Condition> remembered = {};
  Filters get _filters => Filters(
    groups: groups,
    payment: payment,
    radius: radius,
    alphabetical: alphabetical,
    good: goodPriceOnly,
  );
  Future<void> _pendingWrite = Future.value();
  Future<void> _writeFilters(Set<Condition> enabled) {
    final value = _filters.encode(enabled);
    final write = _pendingWrite.then(
      (_) => enabled.isEmpty
          ? prefs.remove(filtersKey)
          : prefs.setString(filtersKey, value),
    );
    _pendingWrite = write.catchError((Object _) {});
    return write;
  }

  void _rememberChange(Condition field) {
    if (!remembered.contains(field)) return;
    unawaited(
      _writeFilters(remembered).catchError((Object _) {
        _message('검색 조건을 저장하지 못했어요.');
      }),
    );
  }

  Future<void> _configure(BuildContext ctx) =>
      showRememberOptions(ctx, _filters, remembered, (enabled) async {
        await _writeFilters(enabled);
        if (mounted) setState(() => remembered = enabled);
      });

  List<Hit> hits = [];
  Payment payment = Payment.local;
  bool alphabetical = false, goodPriceOnly = false;
  Set<String> groups = {};
  LatLng center = station;
  LatLng? gps;
  List<double>? bounds;
  String place = '시청역';
  String? failure;
  bool busy = true, locating = false, searched = false;
  _Layout layout = _Layout.split;
  bool fullscreen = false;

  void _toggleFullscreen() => setState(() => fullscreen = !fullscreen);

  void _toggleMapSize() => setState(() {
    layout = layout == _Layout.expanded ? _Layout.split : _Layout.expanded;
  });

  void _restoreLayout() => setState(() => layout = _Layout.split);
  int radius = 500, revision = 0, focusRevision = 0;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && widget.useLocation) unawaited(_locate(automatic: true));
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    catalog?.close();
    super.dispose();
  }

  bool _backgrounded = false;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // The permission sheet also causes a short inactive/resumed transition.
    if (state == AppLifecycleState.paused) _backgrounded = true;
    if (state == AppLifecycleState.resumed && _backgrounded) {
      _backgrounded = false;
      if (catalog != null &&
          (_checkedAt == null ||
              DateTime.now().difference(_checkedAt!) >=
                  const Duration(minutes: 5))) {
        _checkVersion();
      }
    }
  }

  DateTime? _checkedAt;
  Future<void> _checkVersion() async {
    final db = catalog!;
    final previous = db.info?.version;
    try {
      await db.checkVersion();
      if (!mounted || db != catalog) return;
      _checkedAt = DateTime.now();
      if (searched && (areaResult?.version ?? previous) != db.info?.version) {
        await _refresh();
      } else {
        setState(() {});
      }
    } catch (_) {
      if (mounted && !searched && db.info == null) {
        _message('자료 기준일을 확인하지 못했어요. 검색할 때 다시 확인합니다.');
      }
    }
  }

  Future<void> _load() async {
    setState(() {
      busy = true;
      failure = null;
    });
    try {
      final db = await Catalog.open();
      final fav = await prefs.getStringList('favorites') ?? [],
          history = await prefs.getStringList('recent') ?? [];
      final localRegions = SavedRegion.read(
        await prefs.getStringList(regionKey),
      );
      final (selection, enabled) = Filters.read(
        await prefs.getString(filtersKey),
        styles.keys,
      );
      if (!mounted) {
        db.close();
        return;
      }
      setState(() {
        busy = false;
        catalog = db;
        saved = fav.toSet();
        recent = history;
        regions = localRegions;
        remembered = enabled;
        payment = selection.payment;
        goodPriceOnly = selection.good;
        radius = selection.radius;
        alphabetical = selection.alphabetical;
        groups = selection.groups;
      });
      await _checkVersion();
    } catch (_) {
      if (mounted) {
        setState(() {
          failure = '가맹점 자료를 열 수 없습니다.';
          busy = false;
        });
      }
    }
  }

  Future<AreaResult> _page(int token, {int offset = 0}) {
    final box = bounds;
    final categories = Set.of(groups);
    if (goodPriceOnly) {
      return catalog!.goodPriceArea(
        center,
        radius,
        categories,
        payment: payment,
        bounds: box,
      );
    }
    return box == null
        ? catalog!.nearby(
            center,
            radius,
            categories,
            payment: payment,
            offset: offset,
            cancelled: () => !mounted || token != revision,
          )
        : catalog!.viewport(
            center,
            box,
            categories,
            payment: payment,
            street: streetLevel,
            offset: offset,
            previous: offset == 0 ? null : areaResult,
            cancelled: () => !mounted || revision != token,
          );
  }

  Future<void> _refresh() async {
    if (catalog == null) return;
    final token = ++revision;
    setState(() {
      busy = true;
      searched = true;
      hits = [];
      areaResult = null;
      loadingMore = false;
      failure = null;
    });
    try {
      final area = await _page(token);
      if (mounted && token == revision) {
        setState(() {
          hits = orderedHits(area.items, alphabetical: alphabetical);
          areaResult = area;
          busy = false;
        });
      }
    } catch (_) {
      if (mounted && token == revision) {
        setState(() {
          failure = '주변 가맹점을 불러오지 못했습니다.';
          fullscreen = false;
          layout = _Layout.split;
          busy = false;
        });
      }
    }
  }

  Future<void> _more() async {
    final current = areaResult;
    if (loadingMore || current == null || !current.hasMore) return;
    final token = revision;
    setState(() => loadingMore = true);
    try {
      final next = await _page(token, offset: current.items.length);
      if (!mounted || token != revision) return;
      if (next.version != current.version) {
        await _refresh();
        return;
      }
      final combined = current.append(next);
      setState(() {
        areaResult = combined;
        hits = orderedHits(combined.items, alphabetical: alphabetical);
      });
    } catch (_) {
      if (mounted && token == revision) {
        _message('목록을 더 불러오지 못했어요. 다시 시도해 주세요.');
      }
    } finally {
      if (mounted && token == revision) setState(() => loadingMore = false);
    }
  }

  void _move(
    LatLng p,
    String name, {
    List<double>? area,
    bool street = false,
    Entry? store,
  }) {
    setState(() {
      center = p;
      place = name;
      bounds = area;
      streetLevel = street;
      selected = store;
      selectedVersion = catalog?.info?.version;
      if (area == null) focusRevision++;
    });
    _refresh();
  }

  void _selectGroups(Set<String> next) {
    setState(() {
      groups = next;
      selected = null;
      revision++;
    });
    _rememberChange(Condition.categories);
    final map = mapKey.currentState;
    if (map == null) {
      _refresh();
    } else {
      map.searchArea();
    }
  }

  void _toggleGoodPrice(bool value) {
    final changed = goodPriceOnly != value;
    setState(() {
      goodPriceOnly = value;
      selected = null;
    });
    if (changed) _rememberChange(Condition.good);
    if (searched || layout == _Layout.list) {
      _refresh();
    } else {
      mapKey.currentState?.searchArea() ?? _refresh();
    }
  }

  void _focusStore(Entry e) {
    if (e.point == null) return;
    setState(() {
      if (layout == _Layout.list) layout = _Layout.split;
      selected = e;
      selectedVersion = areaResult?.version ?? catalog?.info?.version;
      focusRevision++;
    });
  }

  void _message(String s, {SnackBarAction? action}) {
    if (mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(s), action: action));
    }
  }

  Future<void> _locate({bool automatic = false}) async {
    if (locating) return;
    if (!widget.useLocation) {
      if (!automatic) widget.manageConsent();
      return;
    }
    final initialFocus = focusRevision;
    final initialQuery = revision;
    bool stillRelevant() =>
        mounted &&
        initialFocus == focusRevision &&
        initialQuery == revision &&
        (!automatic || mapKey.currentState?.moved != true);
    setState(() => locating = true);
    try {
      const key = 'locationPromptShown';
      final permission = await locationAccess(
        automatic: automatic,
        check: Geolocator.checkPermission,
        wasAsked: () async => await prefs.getBool(key) ?? false,
        remember: () => prefs.setBool(key, true),
        request: Geolocator.requestPermission,
      );
      if (!stillRelevant()) return;
      if (permission != LocationPermission.always &&
          permission != LocationPermission.whileInUse) {
        if (!automatic) {
          _message(
            '내 위치를 사용하려면 위치 권한을 허용해 주세요. 장소 검색은 계속 이용할 수 있어요.',
            action: permission == LocationPermission.deniedForever
                ? SnackBarAction(
                    label: '설정',
                    onPressed: Geolocator.openAppSettings,
                  )
                : null,
          );
        }
        return;
      }
      // Android's native LocationManager checks service availability itself.
      // A separate Play Services settings query can hang before the GPS timeout.
      final timeout = Duration(seconds: automatic ? 10 : 20);
      final settings = Platform.isAndroid
          ? AndroidSettings(
              accuracy: LocationAccuracy.high,
              forceLocationManager: true,
              timeLimit: timeout,
            )
          : LocationSettings(
              accuracy: LocationAccuracy.high,
              timeLimit: timeout,
            );
      final position = await Geolocator.getCurrentPosition(
        locationSettings: settings,
      );
      // A late fix must never replace a search or pan made while GPS was pending.
      if (!stillRelevant()) return;
      final point = LatLng(position.latitude, position.longitude);
      setState(() {
        gps = point;
        center = point;
        place = '내 위치';
        selected = null;
        bounds = null;
        streetLevel = false;
        if (layout == _Layout.list) layout = _Layout.split;
        hits = [];
        areaResult = null;
        searched = false;
        if (catalog != null) {
          failure = null;
          busy = false;
        }
        loadingMore = false;
        revision++;
        focusRevision++;
      });
    } on LocationServiceDisabledException {
      if (!automatic && stillRelevant()) {
        _message(
          '휴대폰 위치 서비스를 켜 주세요.',
          action: SnackBarAction(
            label: '설정',
            onPressed: Geolocator.openLocationSettings,
          ),
        );
      }
    } catch (_) {
      if (!automatic && stillRelevant()) {
        _message('위치를 확인할 수 없습니다. 동네나 장소를 검색해 주세요.');
      }
    } finally {
      if (mounted) setState(() => locating = false);
    }
  }

  Future<void> _remember(String query) async {
    recent = [query, ...recent.where((v) => v != query)].take(6).toList();
    try {
      await prefs.setStringList('recent', recent);
    } catch (_) {
      _message('최근 검색어를 저장하지 못했습니다.');
    }
  }

  Future<void> _search() async {
    if (catalog == null) return;
    final e = await Navigator.push<Entry>(
      context,
      MaterialPageRoute(
        builder: (_) => Lookup(
          catalog!,
          recent,
          _remember,
          payment: payment,
          regions: [for (final r in regions) r.place],
        ),
      ),
    );
    if (!mounted || e == null) return;
    if (e.id == null) {
      if (e.point != null) {
        if (layout == _Layout.list) layout = _Layout.split;
        _move(e.point!, e.name);
      }
    } else {
      await _detail(e, external: true);
    }
  }

  Future<void> _detail(Entry e, {bool external = false}) async {
    if (external && e.point != null) {
      if (!payment.accepts(e.bits)) {
        payment = e.local ? Payment.local : Payment.onnuri;
      }
      if (!e.goodPrice) goodPriceOnly = false;
      if (layout == _Layout.list) layout = _Layout.split;
      _move(e.point!, e.name, store: e);
    } else {
      _focusStore(e);
    }
    bool writing = false;
    var details = catalog!.detail(e);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      barrierColor: Colors.black12,
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * .58,
      ),
      showDragHandle: true,
      useSafeArea: true,
      builder: (sheet) => StatefulBuilder(
        builder: (ctx, update) => FutureBuilder<Entry>(
          future: details,
          builder: (ctx, snapshot) {
            if (snapshot.hasError) {
              return SafeArea(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(e.name, style: Theme.of(ctx).textTheme.titleMedium),
                      const Text('상세 정보를 불러오지 못했어요.'),
                      TextButton(
                        onPressed: () =>
                            update(() => details = catalog!.detail(e)),
                        child: const Text('다시 시도'),
                      ),
                    ],
                  ),
                ),
              );
            }
            if (!snapshot.hasData) {
              return SafeArea(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(e.name, style: Theme.of(ctx).textTheme.titleMedium),
                      const SizedBox(height: 18),
                      const LinearProgressIndicator(),
                    ],
                  ),
                ),
              );
            }
            final store = snapshot.requireData;
            final liked = store.isSaved(saved);
            return SafeArea(
              top: false,
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(22, 0, 22, 22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (store.onnuri) ...[
                      OnnuriLabel(store),
                      if (store.market.isNotEmpty)
                        Text(
                          store.market,
                          style: const TextStyle(
                            fontSize: 13,
                            color: brandMuted,
                          ),
                        ),
                      const SizedBox(height: 4),
                    ],
                    if (store.goodPrice)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Wrap(
                          spacing: 8,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            const GoodPriceBadge(),
                            Text(
                              "행정안전부 ${catalog!.info!.sourceDate('good')} 기준",
                              style: const TextStyle(
                                color: brandMuted,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                    Text(
                      store.industry,
                      style: const TextStyle(
                        color: brandPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            store.name,
                            style: const TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.w900,
                              color: brandInk,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: liked ? '즐겨찾기 해제' : '즐겨찾기 저장',
                          icon: Icon(
                            liked ? Icons.bookmark : Icons.bookmark_border,
                            semanticLabel: liked ? '즐겨찾기 해제' : '즐겨찾기 저장',
                            color: brandPrimary,
                          ),
                          onPressed: writing
                              ? null
                              : () async {
                                  update(() => writing = true);
                                  final next = {...saved};
                                  if (liked) {
                                    next.remove(store.id);
                                    next.remove(store.alias);
                                  } else {
                                    next.add(store.id!);
                                  }
                                  try {
                                    await prefs.setStringList(
                                      'favorites',
                                      next.toList(),
                                    );
                                    if (mounted) setState(() => saved = next);
                                  } catch (_) {
                                    _message('즐겨찾기 저장에 실패했습니다.');
                                  }
                                  if (ctx.mounted) {
                                    update(() => writing = false);
                                  }
                                },
                        ),
                      ],
                    ),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.place_outlined),
                      title: Text(store.address),
                      subtitle: Text(
                        store.point == null ? '위치 미확인' : '건물 기준 위치',
                      ),
                      trailing: IconButton(
                        tooltip: '주소 복사',
                        icon: const Icon(Icons.copy, size: 18),
                        onPressed: () async {
                          await Clipboard.setData(
                            ClipboardData(text: store.address),
                          );
                          _message('주소를 복사했습니다.');
                        },
                      ),
                    ),
                    StoreActions(store, catalog!.info!),
                    const SizedBox(height: 6),
                    StoreContact(store),
                    if (store.phone != null && store.phoneDate != null)
                      Text(
                        '전화번호 자료 · ${store.phoneDate} 기준',
                        style: const TextStyle(color: brandMuted, fontSize: 12),
                      ),
                    const Divider(),
                    const SizedBox(height: 8),
                    if (store.local) MerchantStatus(date: catalog!.info!.date),
                    if (store.onnuri) ...[
                      const SizedBox(height: 8),
                      Text(
                        '소상공인시장진흥공단 · ${catalog!.info!.sourceDate("onnuri")} 기준',
                        style: const TextStyle(fontSize: 13, color: brandMuted),
                      ),
                      Text(
                        '온누리상품권 ${store.types} 등록 가맹점',
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          color: brandPrimary,
                        ),
                      ),
                      const Text(
                        '등록 정보와 실제 결제 가능 여부는 다를 수 있습니다. 방문 전 매장에 확인해 주세요.',
                        style: TextStyle(fontSize: 12, color: brandMuted),
                      ),
                    ],
                    if (store.point == null)
                      const Padding(
                        padding: EdgeInsets.only(top: 10),
                        child: Text(
                          '건물 위치를 확인하지 못해 지도를 이동할 수 없어요.',
                          style: TextStyle(color: brandMuted),
                        ),
                      ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Future<void> _choose(List<Hit> matches) async {
    if (matches.length == 1) {
      await _detail(matches.first.entry);
      return;
    }
    _focusStore(matches.first.entry);
    final e = await showModalBottomSheet<Entry>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      builder: (_) => BuildingStores(matches),
    );
    if (mounted && e != null) await _detail(e);
  }

  Future<void> _favorites() async {
    final db = catalog;
    if (db == null) return;
    final point = await mapKey.currentState?.visibleCenter();
    if (!mounted) return;
    final entry = await Navigator.push<Entry>(
      context,
      MaterialPageRoute(
        builder: (_) => SavedPlaces(
          center: point,
          regions: regions,
          save: (next) async {
            if (next.isEmpty) {
              await prefs.remove(regionKey);
            } else {
              await prefs.setStringList(regionKey, [
                for (final item in next) item.encode(),
              ]);
            }
            if (mounted) setState(() => regions = next);
          },
          loadStores: () => db.saved(saved),
        ),
      ),
    );
    if (!mounted || entry == null) return;
    if (entry.id == null) {
      if (layout == _Layout.list) layout = _Layout.split;
      _move(entry.point!, entry.name);
    } else {
      await _detail(entry, external: true);
    }
  }

  @override
  Widget build(BuildContext context) => HomeBackScope(
    onBack: fullscreen
        ? _toggleFullscreen
        : layout == _Layout.split
        ? null
        : _restoreLayout,
    child: Scaffold(
      body: SafeArea(
        top: fullscreen,
        child: Column(
          children: [
            if (!fullscreen) ...[
              ExplorerHeader(
                onSearch: catalog == null ? null : _search,
                onLocate: locating ? null : _locate,
                locating: locating,
                onSaved: _favorites,
                onInfo: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => CatalogInfo(
                      info: catalog?.info,
                      configureFilters: catalog == null ? null : _configure,
                      manageConsent: widget.manageConsent,
                    ),
                  ),
                ),
              ),
              PaymentBar(
                payment,
                catalog == null
                    ? null
                    : (next) {
                        payment = next;
                        _rememberChange(Condition.payment);
                        _toggleGoodPrice(goodPriceOnly);
                      },
              ),
              CategoryFilter(
                selected: groups,
                onChanged: catalog == null ? null : _selectGroups,
              ),
            ],
            if (layout != _Layout.list)
              Expanded(
                key: const ValueKey('merchant-map'),
                flex: 5,
                child: MerchantMap(
                  key: mapKey,
                  // A selection is a separate overlay, outside the pin list.
                  // Never reinsert a pin from a superseded catalog snapshot.
                  selected: selectedVersion == catalog?.info?.version
                      ? selected
                      : null,
                  onAreaUnavailable: _refresh,
                  center: center,
                  location: gps,
                  hits: areaResult?.pins ?? hits,
                  focusRevision: focusRevision,
                  searchRadius: searched && bounds == null ? radius : null,
                  onPick: _choose,
                  fullscreen: fullscreen,
                  expanded: layout == _Layout.expanded,
                  initialSearch: !searched && catalog != null,
                  searching: busy && catalog != null,
                  onToggleFullscreen: _toggleFullscreen,
                  onToggleSize: _toggleMapSize,
                  onArea: (p, box, street) =>
                      _move(p, '지도 영역', area: box, street: street),
                ),
              ),
            if (!fullscreen && layout != _Layout.expanded) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 13, 6, 4),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            place,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: brandMuted,
                              fontSize: 12,
                            ),
                          ),
                          Text(
                            busy
                                ? (catalog == null ? '지도 준비 중' : '가맹점 조회 중')
                                : failure != null
                                ? '연결 확인'
                                : !searched
                                ? '어디서 쓸 수 있을까요?'
                                : '주변 가맹점 ${(areaResult?.count ?? hits.length).toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',')}곳',
                            style: const TextStyle(
                              fontSize: 19,
                              letterSpacing: -.8,
                              fontWeight: FontWeight.w800,
                              color: brandInk,
                            ),
                          ),
                        ],
                      ),
                    ),
                    PopupMenuButton<int>(
                      tooltip: '검색 반경',
                      onSelected: catalog == null
                          ? null
                          : (v) {
                              setState(() {
                                selected = null;
                                radius = v;
                                focusRevision++;
                                bounds = null;
                              });
                              _rememberChange(Condition.radius);
                              _refresh();
                            },
                      itemBuilder: (_) => [
                        for (final m in radii)
                          PopupMenuItem(
                            value: m,
                            child: Text('반경 ${formatDistance(m.toDouble())}'),
                          ),
                      ],
                      child: Padding(
                        padding: const EdgeInsets.all(8),
                        child: Text(
                          bounds == null
                              ? '반경 ${formatDistance(radius.toDouble())} ▾'
                              : '화면 영역 ▾',
                          style: const TextStyle(
                            color: brandPrimary,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: layout == _Layout.list ? '지도 보기' : '목록 펼치기',
                      onPressed: () => setState(
                        () => layout = layout == _Layout.list
                            ? _Layout.split
                            : _Layout.list,
                      ),
                      icon: Icon(
                        layout == _Layout.list
                            ? Icons.map_outlined
                            : Icons.unfold_more,
                      ),
                    ),
                  ],
                ),
              ),
              if (catalog != null)
                NearbyControls(
                  alphabetical: alphabetical,
                  goodPriceOnly: goodPriceOnly,
                  onSort: (value) => setState(() {
                    alphabetical = value;
                    _rememberChange(Condition.alphabetical);
                    hits = orderedHits(hits, alphabetical: value);
                  }),
                  onFilter: _toggleGoodPrice,
                ),
              if (areaResult?.hasMore == true && alphabetical)
                Text(
                  '불러온 ${hits.length}곳 기준 · 더 보기 시 다시 정렬합니다.',
                  style: const TextStyle(color: brandMuted, fontSize: 12),
                ),
              Expanded(
                flex: 4,
                child: busy
                    ? const Center(child: CircularProgressIndicator())
                    : failure != null
                    ? Center(
                        child: TextButton(
                          onPressed: catalog == null ? _load : _refresh,
                          child: Text('$failure 다시 시도'),
                        ),
                      )
                    : !searched
                    ? Center(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.symmetric(
                            vertical: 14,
                            horizontal: 12,
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.storefront_rounded,
                                size: 42,
                                color: brandPrimary,
                              ),
                              const SizedBox(height: 12),
                              Text(
                                locating
                                    ? '현재 위치를 확인하고 있어요.'
                                    : gps != null
                                    ? '업종을 선택하거나 내 주변 가맹점을 검색해 보세요.'
                                    : '동네나 상호를 검색하거나 내 위치를 눌러 보세요.',
                                textAlign: TextAlign.center,
                                style: const TextStyle(color: brandMuted),
                              ),
                              const SizedBox(height: 16),
                              FilledButton.icon(
                                onPressed: _refresh,
                                icon: const Icon(Icons.search),
                                label: Text('$place 주변 검색'),
                              ),
                              if (catalog?.info != null)
                                Padding(
                                  padding: const EdgeInsets.only(top: 12),
                                  child: Text(
                                    payment == Payment.local
                                        ? '대전시 자료 · ${catalog!.info!.date} 기준'
                                        : '온누리상품권 · ${catalog!.info!.sourceDate("onnuri")} 기준',
                                    style: const TextStyle(
                                      color: brandMuted,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      )
                    : hits.isEmpty
                    ? Center(
                        child: Text(
                          goodPriceOnly
                              ? '이 범위에 확인된 착한가격업소가 없습니다.\n반경이나 업종을 바꿔 보세요.'
                              : '주변에 표시할 가맹점이 없습니다.\n반경이나 업종을 바꿔 보세요.',
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: brandMuted),
                        ),
                      )
                    : ListView.separated(
                        key: ValueKey((
                          revision,
                          alphabetical,
                          alphabetical ? hits.length : 0,
                        )),
                        padding: EdgeInsets.zero,
                        itemCount:
                            hits.length + (areaResult?.hasMore == true ? 1 : 0),
                        separatorBuilder: (_, __) =>
                            const Divider(height: 1, indent: 75),
                        itemBuilder: (_, i) => i == hits.length
                            ? TextButton(
                                onPressed: loadingMore ? null : _more,
                                child: Text(
                                  loadingMore ? '불러오는 중…' : '가맹점 더 보기',
                                ),
                              )
                            : StoreRow(
                                hits[i].entry,
                                trailing: formatDistance(hits[i].meters),
                                onTap: () => _detail(hits[i].entry),
                              ),
                      ),
              ),
            ],
          ],
        ),
      ),
    ),
  );
}
