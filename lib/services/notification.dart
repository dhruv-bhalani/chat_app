import 'dart:io';

import 'package:permission_handler/permission_handler.dart';

/// All runtime permissions used by Chat App across messaging, media, and calls.
List<Permission> appRequiredPermissions() => <Permission>[
      Permission.notification,
      Permission.camera,
      Permission.microphone,
      Permission.photos,
      if (Platform.isAndroid) Permission.bluetoothConnect,
      if (Platform.isAndroid) Permission.storage,
    ];

/// Checks current status for every required permission without prompting.
Future<Map<Permission, PermissionStatus>> checkAllPermissionStatuses() async {
  final result = <Permission, PermissionStatus>{};
  for (final permission in appRequiredPermissions()) {
    try {
      result[permission] = await permission.status;
    } catch (_) {
      result[permission] = PermissionStatus.denied;
    }
  }
  return result;
}

/// Requests all non-granted runtime permissions together in a single batch call.
Future<
    ({
      int granted,
      int total,
      bool anyPermanentlyDenied,
      Map<Permission, PermissionStatus> statuses,
    })> requestAllPermissionsAtOnce() async {
  final all = appRequiredPermissions();
  final statuses = await checkAllPermissionStatuses();
  final pending = all.where((p) {
    final s = statuses[p];
    return s != null && !s.isGranted && !s.isLimited && !s.isPermanentlyDenied;
  }).toList();

  if (pending.isNotEmpty) {
    try {
      final updated = await pending.request();
      statuses.addAll(updated);
    } catch (_) {
      // Keep existing statuses if platform rejects a batch request.
    }
  }

  var granted = 0;
  var permanentlyDenied = false;
  for (final p in all) {
    final s = statuses[p];
    if (s != null && (s.isGranted || s.isLimited)) {
      granted++;
    } else if (s != null && s.isPermanentlyDenied) {
      permanentlyDenied = true;
    }
  }

  return (
    granted: granted,
    total: all.length,
    anyPermanentlyDenied: permanentlyDenied,
    statuses: statuses,
  );
}

/// Requests all runtime permissions required by Chat App at startup
/// without blocking or recursively looping if a user denies one.
Future<void> permissions() async {
  try {
    await requestAllPermissionsAtOnce();
  } catch (_) {
    // Do not crash or stall app launch if a platform denies a permission check.
  }
}
