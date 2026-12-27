import 'dart:developer';

import 'package:chat_app/helper/sher_helper.dart';
import 'package:chat_app/routes/routes.dart';
import 'package:chat_app/services/notification_service.dart';
import 'package:chat_app/theme/app_theme.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'firebase_options.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  // Register top-level background handler BEFORE runApp so killed-state
  // messages and incoming calls always trigger notifications.
  FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

  await Notifications.notifications.initialize();

  final isDarkMode = await ShrHelper().getIsDarkMode();

  String? token = await FirebaseMessaging.instance.getToken();
  log("FCM Token: $token");

  runApp(MyApp(isDarkMode: isDarkMode));
}

class MyApp extends StatelessWidget {
  final bool isDarkMode;

  const MyApp({super.key, required this.isDarkMode});

  @override
  Widget build(BuildContext context) {
    return GetMaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Chat App',
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: isDarkMode ? ThemeMode.dark : ThemeMode.light,
      getPages: Routes.page,
    );
  }
}
