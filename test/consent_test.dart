import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ontong_map/consent.dart';
import 'package:ontong_map/components.dart';

class _Store extends ConsentStore {
  ConsentRecord? record;
  bool failRead = false;
  bool failWrite = false;

  @override
  Future<ConsentRecord?> load() async {
    if (failRead) throw StateError('read');
    return record;
  }

  @override
  Future<void> save(ConsentRecord? next) async {
    if (failWrite) throw StateError('write');
    record = next;
  }
}

Widget _app(_Store store) => MaterialApp(
  home: ConsentGate(
    store: store,
    builder: (location, manage) => Scaffold(
      body: Builder(
        builder: (context) => Column(
          children: [
            Text(location ? '현재 위치' : '시청역'),
            TextButton(
              onPressed: () => Navigator.of(context).push<void>(
                MaterialPageRoute(
                  builder: (_) => CatalogInfo(manageConsent: manage),
                ),
              ),
              child: const Text('정보'),
            ),
          ],
        ),
      ),
    ),
  ),
);

Future<void> _tap(WidgetTester t, String label) async {
  final target = find.textContaining(label);
  await t.scrollUntilVisible(target, 240);
  await t.ensureVisible(target);
  await t.pumpAndSettle();
  await t.tap(target);
  await t.pumpAndSettle();
}

void main() {
  test('동의 문안 버전과 필수 항목, 기기 기록을 모두 확인한다', () {
    final stamp = DateTime.utc(2026, 12, 14);
    final raw = ConsentRecord(stamp, false).encode();
    expect(ConsentRecord.parse(raw)?.accepted, stamp);
    expect(ConsentRecord.parse(raw)?.location, false);
    for (final invalid in [
      null,
      '{}',
      '{',
      raw.replaceAll(ConsentRecord.version, 'old'),
      raw.replaceAll(ConsentRecord.version, '2026-12-14.1'),
      raw.replaceFirst('"maps":true', '"maps":false'),
      raw.replaceFirst('"overseas":true', '"overseas":false'),
      raw.replaceFirst('2026-12-14T', 'oops'),
    ]) {
      expect(ConsentRecord.parse(invalid), isNull);
    }
  });

  testWidgets('자세히 보기는 해당 설명만 표시하고 체크 상태와 저장 기록을 바꾸지 않는다', (t) async {
    final store = _Store();
    await t.pumpWidget(_app(store));
    await t.pumpAndSettle();
    expect(find.textContaining('IP로 지역을 추정'), findsOneWidget);
    expect(find.textContaining('필수 동의를 거부하면'), findsOneWidget);
    await _tap(t, '검색 서비스 국외');
    const details = ['네이버클라우드㈜', 'privacy@supabase.io', '이동 경로를 기록하지'];
    expect(find.text('자세히 보기'), findsNWidgets(3));
    for (var i = 0; i < details.length; i++) {
      final button = find.text('자세히 보기').at(i);
      await t.ensureVisible(button);
      await t.tap(button);
      await t.pumpAndSettle();
      for (final text in details) {
        expect(
          find.textContaining(text),
          text == details[i] ? findsOneWidget : findsNothing,
        );
      }
      if (i == 1) {
        expect(find.textContaining('1일간 보관'), findsOneWidget);
        expect(find.textContaining('원격 조회'), findsOneWidget);
        await t.binding.handlePopRoute();
      } else {
        if (i == 0) expect(find.textContaining('14일'), findsOneWidget);
        await t.tap(find.text('닫기'));
      }
      await t.pumpAndSettle();
      expect(find.textContaining(details[i]), findsNothing);
      expect(
        t
            .widgetList<CheckboxListTile>(find.byType(CheckboxListTile))
            .map((w) => w.value),
        [false, true, false],
      );
      expect(store.record, isNull);
    }
  });

  testWidgets('작은 화면에서 내 위치를 선택해도 필수 동의가 없으면 시작하지 않는다', (t) async {
    t.view.physicalSize = const Size(320, 568);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    final store = _Store();
    await t.pumpWidget(_app(store));
    await t.pumpAndSettle();
    await _tap(t, '네이버 지도 이용정보');
    await _tap(t, '내 위치 사용');
    await _tap(t, '동의하고 시작하기');
    expect(store.record, isNull);
    expect(find.text('정보'), findsNothing);
    await t.scrollUntilVisible(find.textContaining('검색 서비스 국외'), -200);
    await _tap(t, '검색 서비스 국외');
    await _tap(t, '동의하고 시작하기');
    expect(store.record?.location, isTrue);
    expect(find.text('현재 위치'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('거절하면 온라인 홈을 만들지 않고 다시 선택할 수 있다', (t) async {
    final store = _Store();
    await t.pumpWidget(_app(store));
    await t.pumpAndSettle();
    expect(find.text('정보'), findsNothing);
    await _tap(t, '네이버 지도 이용정보');
    await _tap(t, '동의하고 시작하기');
    expect(store.record, isNull);
    await _tap(t, '동의하지 않기');
    expect(find.text('정보'), findsNothing);
    expect(find.text('개인정보처리방침'), findsOneWidget);
    await _tap(t, '동의 항목 보기');
    expect(
      t
          .widgetList<CheckboxListTile>(find.byType(CheckboxListTile))
          .every((w) => w.value == false),
      isTrue,
    );
  });

  testWidgets('필수 동의만으로 시청역에서 시작하고 위치를 변경하거나 전체 철회할 수 있다', (t) async {
    final store = _Store();
    await t.pumpWidget(_app(store));
    await t.pumpAndSettle();
    await _tap(t, '네이버 지도 이용정보');
    await _tap(t, '검색 서비스 국외');
    await _tap(t, '동의하고 시작하기');
    expect(find.text('시청역'), findsOneWidget);
    expect(store.record?.location, isFalse);

    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(_app(store));
    await t.pumpAndSettle();
    expect(find.text('시청역'), findsOneWidget);
    for (final expected in [true, false]) {
      await t.tap(find.text('정보'));
      await t.pumpAndSettle();
      await _tap(t, '이용 동의 관리');
      expect(find.textContaining('마지막 동의'), findsOneWidget);
      await _tap(t, '내 위치 사용');
      await _tap(t, '변경사항 저장');
      expect(store.record?.location, expected);
      expect(find.text(expected ? '현재 위치' : '시청역'), findsOneWidget);
    }
    await t.tap(find.text('정보'));
    await t.pumpAndSettle();
    await _tap(t, '이용 동의 관리');
    await _tap(t, '동의 철회하고 지도 닫기');
    expect(store.record, isNull);
    expect(find.text('정보'), findsNothing);
    expect(find.text('동의 항목 보기'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(_app(store));
    await t.pumpAndSettle();
    expect(find.text('정보'), findsNothing);
  });

  testWidgets('기기 저장 오류 시 지도와 검색을 시작하지 않는다', (t) async {
    final store = _Store()..failRead = true;
    await t.pumpWidget(_app(store));
    await t.pumpAndSettle();
    expect(find.text('정보'), findsNothing);
    store.failRead = false;
    store.failWrite = true;
    await t.tap(find.text('다시 시도'));
    await t.pumpAndSettle();
    await _tap(t, '네이버 지도 이용정보');
    await _tap(t, '검색 서비스 국외');
    await _tap(t, '동의하고 시작하기');
    expect(find.textContaining('저장하지 못했습니다'), findsOneWidget);
    expect(find.text('정보'), findsNothing);
    expect(store.record, isNull);
  });
}
