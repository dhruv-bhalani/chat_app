import 'dart:io';

import 'package:permission_handler/permission_handler.dart';

/// Requests all runtime permissions required by Chat App at startup
/// without blocking or recursively looping if a user denies one.
Future<void> permissions() async {
  final toRequest = <Permission>[
    Permission.notification,
    Permission.camera,
    Permission.microphone,
    Permission.photos,
    if (Platform.isAndroid) Permission.bluetoothConnect,
    if (Platform.isAndroid) Permission.storage,
  ];

  try {
    final pending = <Permission>[];
    for (final permission in toRequest) {
      final status = await permission.status;
      if (status.isDenied) {
        pending.add(permission);
      }
    }

    if (pending.isNotEmpty) {
      await pending.request();
    }
  } catch (_) {
    // Do not crash or stall app launch if a platform denies a permission check.
  }
}
