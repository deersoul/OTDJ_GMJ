import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:flutter_naver_map/flutter_naver_map.dart';
import 'package:latlong2/latlong.dart';
import 'brand.dart';
import 'catalog.dart';
import 'components.dart';

const naverClientId = String.fromEnvironment('NAVER_MAP_CLIENT_ID');
NLatLng nativePoint(LatLng p) => NLatLng(p.latitude, p.longitude);

const _nameZoom = 18.0;

/// Group by screen cell until street level, then keep only exact co-locations together.
Iterable<List<Hit>> visibleGroups(
  List<Hit> hits,
  NLatLngBounds bounds,
  double zoom,
  Size size, {
  LatLng? focused,
}) {
  final south = bounds.southWest.latitude;
  final west = bounds.southWest.longitude;
  final height = bounds.northEast.latitude - south;
  final width = bounds.northEast.longitude - west;
  if (height <= 0 || width <= 0) return const [];
  final buckets = <(num, num), List<Hit>>{};
  for (final hit in hits) {
    final point = hit.entry.point!;
    final x = (point.longitude - west) / width;
    final y = (point.latitude - south) / height;
    if (x < 0 || x > 1 || y < 0 || y > 1) continue;
    // A selected pin is tappable even when zoomed out. Nearby buildings
    // in its screen cell must not be listed under the same address.
    final key = zoom < _nameZoom && point == focused
        ? (-1, -1)
        : zoom >= _nameZoom
        ? (point.latitude, point.longitude)
        : ((x * size.width / 64).floor(), (y * size.height / 64).floor());
    buckets.putIfAbsent(key, () => []).add(hit);
  }
  return buckets.values;
}

int pinCount(List<Hit> group) =>
    group.fold(0, (total, hit) => total + hit.weight);

String merchantCaption(List<Hit> group, double zoom) {
  if (group.any((h) => h.weight > 1)) return pinCount(group).toString();
  if (group.length == 1) return group.first.entry.name;
  if (zoom < _nameZoom) return group.length.toString();
  final limit = zoom >= 19 ? 5 : 3;
  final sorted = [...group]
    ..sort((a, b) => compareMerchantNames(a.entry, b.entry));
  return [
    for (final hit in sorted.take(limit)) hit.entry.name,
    if (group.length > limit) '외 ${group.length - limit}곳',
  ].join('\n');
}

class MerchantMap extends StatefulWidget {
  final LatLng center;
  final Entry? selected;
  final VoidCallback onAreaUnavailable;
  final LatLng? location;
  final List<Hit> hits;
  final int focusRevision;
  final int? searchRadius;
  final bool fullscreen, expanded, initialSearch, searching;
  final VoidCallback onToggleFullscreen, onToggleSize;
  final void Function(List<Hit>) onPick;
  final void Function(LatLng, List<double>, bool) onArea;
  const MerchantMap({
    super.key,
    required this.center,
    required this.selected,
    required this.onAreaUnavailable,
    required this.location,
    required this.hits,
    required this.focusRevision,
    required this.searchRadius,
    required this.onPick,
    required this.fullscreen,
    required this.initialSearch,
    required this.searching,
    required this.expanded,
    required this.onToggleFullscreen,
    required this.onToggleSize,
    required this.onArea,
  });
  @override
  State<MerchantMap> createState() => MerchantMapState();
}

class MerchantMapState extends State<MerchantMap> {
  NaverMapController? controller;
  int _areaTicket = 0;
  bool _pendingArea = false;

  late Future<void> initialized;
  String? error;
  String clientId = naverClientId;
  bool moved = false, drawing = false, dirty = false;
  @override
  void initState() {
    super.initState();
    initialized = _initialize();
  }

  Future<void> _initialize() async {
    if (clientId.isEmpty) {
      try {
        final json = jsonDecode(
          await rootBundle.loadString("assets/config/maps.local.json"),
        );
        clientId = (json["NAVER_MAP_CLIENT_ID"] as String?)?.trim() ?? "";
      } on FlutterError {
        return;
      }
    }
    if (clientId.isEmpty) return;
    if (!mounted) return;
    await FlutterNaverMap().init(
      clientId: clientId,
      onAuthFailed: (e) {
        if (mounted) {
          setState(
            () => error = e is NQuotaExceededException
                ? '네이버지도 사용 한도에 도달했습니다.'
                : '네이버지도 인증에 실패했습니다. 앱 등록 정보를 확인해 주세요.',
          );
        }
      },
    );
  }

  @override
  void didUpdateWidget(MerchantMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.focusRevision != widget.focusRevision ||
        (widget.searchRadius != null &&
            oldWidget.searchRadius != widget.searchRadius)) {
      moved = false;
      _areaTicket++;
      _pendingArea = false;
      _focus();
    }
    if (oldWidget.hits != widget.hits ||
        oldWidget.location != widget.location ||
        oldWidget.selected != widget.selected) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _redraw();
      });
    }
  }

  Future<void> _focus() async {
    try {
      if (widget.selected case final entry?) {
        await _zoomTo(entry);
        return;
      }
      final radius = widget.searchRadius;
      final center = widget.center;
      if (radius == null) {
        await controller?.updateCamera(
          NCameraUpdate.scrollAndZoomTo(target: nativePoint(center), zoom: 16),
        );
        return;
      }
      final lat = radius / 110000;
      final lon =
          lat / math.max(.01, math.cos(center.latitude * math.pi / 180));
      await controller?.updateCamera(
        NCameraUpdate.fitBounds(
          NLatLngBounds(
            southWest: NLatLng(center.latitude - lat, center.longitude - lon),
            northEast: NLatLng(center.latitude + lat, center.longitude + lon),
          ),
          padding: const EdgeInsets.all(24),
        ),
      );
    } catch (_) {
      _fail();
    }
  }

  Future<void> _zoomTo(Entry entry, {bool cluster = false}) async {
    final map = controller;
    if (map == null) return;
    final ticket = ++_areaTicket;
    try {
      final canceled = await map.updateCamera(
        NCameraUpdate.scrollAndZoomTo(
          target: nativePoint(entry.point!),
          zoom: _nameZoom,
        ),
      );
      // Only a completed number-pin tap requests individual merchants.
      if (cluster &&
          !canceled &&
          mounted &&
          controller == map &&
          ticket == _areaTicket) {
        await searchArea();
      }
    } catch (_) {
      _fail();
    }
  }

  void _fail() {
    if (mounted) setState(() => error = '지도를 불러오지 못했습니다. 연결 상태를 확인해 주세요.');
  }

  Future<NLatLngBounds> _viewport(NaverMapController map, Size size) async {
    // The native map can still report its previous bounds just after Flutter resizes it.
    var bounds = await map.getContentBounds();
    for (var attempt = 0; attempt < 5 && mounted && !dirty; attempt++) {
      final latitude = bounds.center.latitude * math.pi / 180;
      final width =
          (bounds.eastLongitude - bounds.westLongitude) * math.cos(latitude);
      final height = bounds.northLatitude - bounds.southLatitude;
      if ((width / height / size.aspectRatio - 1).abs() < .05) break;
      await Future<void>.delayed(const Duration(milliseconds: 60));
      if (!mounted || controller != map || dirty) break;
      bounds = await map.getContentBounds();
    }
    return bounds;
  }

  Future<void> _redraw() async {
    dirty = true;
    final map = controller;
    if (map == null || drawing || !mounted) return;
    drawing = true;
    try {
      while (dirty && controller == map) {
        if (!mounted) return;
        dirty = false;
        final size = context.size!;
        if (size.isEmpty) break;
        final bounds = await _viewport(map, size);
        if (!mounted || controller != map) break;
        final camera = await map.getCameraPosition();
        if (!mounted || controller != map || dirty) continue;
        final zoom = camera.zoom;
        final selected = widget.selected;
        final points = selected == null
            ? widget.hits
            : [
                Hit(selected, 0),
                for (final hit in widget.hits)
                  if (hit.entry.id != selected.id && hit.weight == 1) hit,
              ];
        final groups = visibleGroups(
          points,
          bounds,
          zoom,
          size,
          focused: selected?.point,
        );
        final markers = <NAddableOverlay>{};
        for (final group in groups) {
          final first = group.first.entry;
          final active = selected != null && first.id == selected.id;
          final cluster =
              !active &&
              (zoom < _nameZoom && group.length > 1 ||
                  group.any((h) => h.weight > 1));
          final marker = NMarker(
            id: first.id!,
            position: nativePoint(first.point!),
            size: cluster
                ? Size(pinCount(group) >= 1000 ? 48 : 38, 28)
                : active
                ? const Size(30, 39)
                : const Size(20, 26),
            isForceShowCaption: active,
            isForceShowIcon: active,
            icon: NOverlayImage.fromAssetImage(
              cluster
                  ? 'assets/markers/cluster.png'
                  : 'assets/markers/s${styles.keys.toList().indexOf(first.category)}.png',
            ),
            isHideCollidedSymbols: true,
            captionAligns: cluster
                ? const [NAlign.center]
                : const [NAlign.bottom, NAlign.top, NAlign.right, NAlign.left],
            caption: NOverlayCaption(
              text: active ? first.name : merchantCaption(group, zoom),
              textSize: cluster || zoom >= _nameZoom ? 12 : 10,
              color: cluster
                  ? Colors.white
                  : active
                  ? brandPrimary
                  : brandInk,
              haloColor: cluster ? Colors.transparent : Colors.white,
              requestWidth: cluster ? 0 : 140,
            ),
          );
          if (active) marker.setZIndex(100);
          marker.setOnTapListener((_) {
            if (cluster) {
              _zoomTo(first, cluster: true);
            } else {
              widget.onPick(group);
            }
          });
          markers.add(marker);
        }
        if (widget.location case final position?) {
          map.getLocationOverlay()
            ..setPosition(nativePoint(position))
            ..setIsVisible(true);
        }
        await map.clearOverlays(type: NOverlayType.marker);
        if (markers.isNotEmpty && mounted && !dirty && controller == map) {
          await map.addOverlayAll(markers);
        }
      }
    } catch (_) {
      if (controller == map) _fail();
    } finally {
      drawing = false;
    }
  }

  Future<LatLng?> visibleCenter() async {
    final map = controller;
    if (map == null) return null;
    try {
      final camera = await map.getCameraPosition();
      if (!mounted || controller != map) return null;
      return LatLng(camera.target.latitude, camera.target.longitude);
    } catch (_) {
      return null;
    }
  }

  Future<void> searchArea() async {
    final ticket = ++_areaTicket;
    final map = controller;
    if (map == null) {
      if (error != null || clientId.isEmpty) {
        widget.onAreaUnavailable();
      } else {
        _pendingArea = true;
      }
      return;
    }
    try {
      // A later gesture must keep its search button even if this request finishes.
      if (moved) setState(() => moved = false);
      final box = await map.getContentBounds();
      final cam = await map.getCameraPosition();
      if (!mounted || ticket != _areaTicket || controller != map) return;
      widget.onArea(LatLng(cam.target.latitude, cam.target.longitude), [
        box.southWest.latitude,
        box.northEast.latitude,
        box.southWest.longitude,
        box.northEast.longitude,
      ], cam.zoom >= _nameZoom);
    } catch (_) {
      if (mounted && ticket == _areaTicket) widget.onAreaUnavailable();
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<void>(
      future: initialized,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.done &&
            clientId.isEmpty &&
            !snapshot.hasError) {
          return const ColoredBox(
            color: Color(0xffedf3ed),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.map_outlined, color: brandPrimary, size: 36),
                  SizedBox(height: 10),
                  Text(
                    '네이버지도 연결 대기',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  Text('아래 목록과 장소 검색을 이용할 수 있어요.'),
                ],
              ),
            ),
          );
        }
        if (error != null || snapshot.hasError) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(error ?? '지도 초기화에 실패했습니다.', textAlign: TextAlign.center),
                TextButton(
                  onPressed: () {
                    setState(() {
                      error = null;
                      controller = null;
                      initialized = _initialize();
                    });
                  },
                  child: const Text('지도 다시 열기'),
                ),
              ],
            ),
          );
        }
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        return NotificationListener<SizeChangedLayoutNotification>(
          onNotification: (_) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) _redraw();
            });
            return false;
          },
          child: SizeChangedLayoutNotifier(
            child: Stack(
              fit: StackFit.expand,
              children: [
                NaverMap(
                  options: NaverMapViewOptions(
                    initialCameraPosition: NCameraPosition(
                      target: nativePoint(widget.center),
                      zoom: 16,
                    ),
                    minZoom: 10,
                    maxZoom: 20,
                    tiltGesturesEnable: false,
                    rotationGesturesEnable: false,
                    locale: const Locale('ko'),
                  ),
                  onMapReady: (map) {
                    controller = map;
                    if (_pendingArea) {
                      _pendingArea = false;
                      searchArea();
                    } else if (widget.searchRadius != null ||
                        widget.selected != null ||
                        widget.location != null) {
                      _focus();
                    }
                    _redraw();
                  },
                  // Gestures only regroup cached pins. Searches are explicit.
                  onCameraIdle: _redraw,
                  onCameraChange: (reason, animated) {
                    if (reason == NCameraUpdateReason.gesture &&
                        !moved &&
                        mounted) {
                      setState(() => moved = true);
                    }
                  },
                ),
                Positioned(
                  top: 10,
                  right: 10,
                  child: Material(
                    color: Colors.white,
                    elevation: 3,
                    shadowColor: Colors.black38,
                    borderRadius: BorderRadius.circular(14),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _mapButton(
                          widget.fullscreen ? '전체화면 닫기' : '전체화면',
                          widget.fullscreen
                              ? Icons.fullscreen_exit_rounded
                              : Icons.fullscreen_rounded,
                          widget.onToggleFullscreen,
                        ),
                        if (!widget.fullscreen) ...[
                          const SizedBox(width: 28, child: Divider(height: 1)),
                          _mapButton(
                            widget.expanded ? '목록 다시 보기' : '지도 넓히기',
                            widget.expanded
                                ? Icons.view_agenda_outlined
                                : Icons.expand_rounded,
                            widget.onToggleSize,
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                if (widget.searching)
                  const Align(
                    alignment: Alignment.topCenter,
                    child: LinearProgressIndicator(),
                  ),
                if (!widget.searching &&
                    (moved ||
                        (widget.initialSearch &&
                            (widget.fullscreen || widget.expanded))))
                  Align(
                    alignment: Alignment.topCenter,
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: FilledButton.tonalIcon(
                        onPressed: searchArea,
                        icon: const Icon(Icons.refresh, size: 16),
                        label: Text(
                          widget.initialSearch ? '이 지역 검색' : '이 지역 재검색',
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _mapButton(String label, IconData icon, VoidCallback onPressed) =>
      IconButton(
        tooltip: label,
        icon: Icon(icon, semanticLabel: label, color: brandInk, size: 25),
        onPressed: onPressed,
        constraints: const BoxConstraints.tightFor(width: 44, height: 44),
      );
}
