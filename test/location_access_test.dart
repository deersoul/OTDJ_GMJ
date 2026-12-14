import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:ontong_map/location_access.dart';

void main() {
  var prompted = false;
  var requests = 0;
  var permission = LocationPermission.denied;
  Future<LocationPermission> access({bool automatic = true}) => locationAccess(
    automatic: automatic,
    check: () async => permission,
    wasAsked: () async => prompted,
    remember: () async {
      prompted = true;
    },
    request: () async {
      requests++;
      return permission;
    },
  );

  setUp(() {
    prompted = false;
    requests = 0;
    permission = LocationPermission.denied;
  });

  test('첫 실행에서 거절하면 다음 실행에서는 다시 묻지 않는다', () async {
    expect(await access(), LocationPermission.denied);
    expect(prompted, isTrue);
    await access();
    expect(requests, 1);
    await access(automatic: false);
    expect(requests, 2);
  });
  test('설정에서 위치 권한을 허용하면 다음 실행부터 재요청 없이 사용한다', () async {
    await access();
    permission = LocationPermission.whileInUse;
    expect(await access(), LocationPermission.whileInUse);
    permission = LocationPermission.always;
    expect(await access(), LocationPermission.always);
    expect(requests, 1);
  });
  test('영구 거부 상태에서 시스템 권한 창을 반복 호출하지 않는다', () async {
    permission = LocationPermission.deniedForever;
    expect(await access(), LocationPermission.deniedForever);
    await access(automatic: false);
    expect(requests, 0);
  });
  testWidgets('시스템 권한 확인이 응답하지 않으면 대기를 끝낸다', (tester) async {
    final pending = locationAccess(
      automatic: true,
      check: () => Completer<LocationPermission>().future,
      wasAsked: () async => false,
      remember: () async {},
      request: () async {
        requests++;
        return LocationPermission.whileInUse;
      },
    );
    final result = expectLater(pending, throwsA(isA<TimeoutException>()));
    await tester.pump(const Duration(seconds: 5));
    await result;
    expect(requests, 0);
  });
}
