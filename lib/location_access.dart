import 'package:geolocator/geolocator.dart';

/// Ask once at launch. A later explicit tap can retry a denied permission.
Future<LocationPermission> locationAccess({
  required bool automatic,
  required Future<LocationPermission> Function() check,
  required Future<bool> Function() wasAsked,
  required Future<void> Function() remember,
  required Future<LocationPermission> Function() request,
}) async {
  final current = await check();
  if (current != LocationPermission.denied) return current;
  if (automatic && await wasAsked()) return current;
  await remember();
  return request();
}
