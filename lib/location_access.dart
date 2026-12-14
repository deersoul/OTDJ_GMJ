import 'package:geolocator/geolocator.dart';

/// Ask once at launch. A later explicit tap can retry a denied permission.
Future<LocationPermission> locationAccess({
  required bool automatic,
  required Future<LocationPermission> Function() check,
  required Future<bool> Function() wasAsked,
  required Future<void> Function() remember,
  required Future<LocationPermission> Function() request,
}) async {
  // Bound platform checks but leave the actual permission dialog to the user.
  const limit = Duration(seconds: 4);
  final current = await check().timeout(limit);
  if (current != LocationPermission.denied) return current;
  if (automatic && await wasAsked().timeout(limit)) return current;
  await remember().timeout(limit);
  return request();
}
