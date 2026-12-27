import 'dart:convert';

import 'package:chat_app/firebase_options.dart';
import 'package:chat_app/helper/sher_helper.dart';
import 'package:chat_app/models/call_model.dart';
import 'package:chat_app/models/chat_model.dart';
import 'package:chat_app/models/group_call_model.dart';
import 'package:chat_app/models/group_model.dart';
import 'package:chat_app/models/user_model.dart';
import 'package:chat_app/routes/routes.dart';
import 'package:chat_app/screens/call/incoming_call_screen.dart';
import 'package:chat_app/screens/group/view/group_chat_screen.dart';
import 'package:chat_app/screens/group/view/incoming_group_call_screen.dart';
import 'package:chat_app/services/call_service.dart';
import 'package:chat_app/services/euth_service.dart';
import 'package:chat_app/services/firestore_service.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:get/get.dart';
import 'package:googleapis_auth/auth_io.dart';
import 'package:http/http.dart' as http;

const String kMessageChannelId = 'chat_messages';
const String kCallChannelId = 'incoming_calls_v3';
const String kSmallIcon = 'ic_stat_chat';
const String kReplyActionId = 'reply_action';
const String kMarkReadActionId = 'mark_read_action';
const String _kRingtoneRawResource = 'call_ringtone';
const MethodChannel _ringtoneChannel =
    MethodChannel('com.example.chat_app/ringtone');

const AndroidNotificationChannel _messageChannel = AndroidNotificationChannel(
  kMessageChannelId,
  'Chat Messages',
  description: 'Instant alerts for direct and group messages.',
  importance: Importance.high,
  playSound: true,
  enableVibration: true,
  showBadge: true,
);

const AndroidNotificationChannel _callChannel = AndroidNotificationChannel(
  kCallChannelId,
  'Incoming Calls',
  description: 'Full-screen ringtone alerts for voice and video calls.',
  importance: Importance.max,
  playSound: true,
  sound: RawResourceAndroidNotificationSound(_kRingtoneRawResource),
  audioAttributesUsage: AudioAttributesUsage.notificationRingtone,
  enableVibration: true,
  showBadge: true,
);

final FlutterLocalNotificationsPlugin _localNotifications =
    FlutterLocalNotificationsPlugin();

/// Top-level background handler for notification action buttons (Direct Reply
/// & Mark as Read) when the app is in background or closed.
@pragma('vm:entry-point')
Future<void> notificationTapBackground(NotificationResponse response) async {
  WidgetsFlutterBinding.ensureInitialized();
  debugPrint(
    'BG notification action: id=${response.id} action=${response.actionId} input="${response.input}"',
  );
  await Notifications.notifications.handleActionResponse(response);
}

/// Top-level FCM background / killed-state handler.
/// MUST be annotated with @pragma('vm:entry-point') so Android can invoke it
/// when the app process is terminated or in the background.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  } catch (_) {}

  try {
    await Notifications.notifications.ensureLocalPluginInitialized();
  } catch (e) {
    debugPrint('FCM BG init error: $e');
    return;
  }

  final data = message.data;
  final type = data['type']?.toString() ?? 'chat';
  final isCall = type == 'call' || type == 'group_call';

  try {
    final prefs = ShrHelper();
    if (isCall) {
      if (!await prefs.getCallAlertsEnabled()) return;
    } else {
      if (!await prefs.getNotificationsEnabled()) return;
    }
  } catch (e) {
    debugPrint('FCM BG prefs error (continuing with alert): $e');
  }

  final title = data['title']?.toString() ??
      message.notification?.title ??
      (isCall ? 'Incoming Call' : 'New Message');
  final body = data['body']?.toString() ??
      message.notification?.body ??
      (isCall ? 'Tap to answer' : 'Tap to open');

  debugPrint('FCM BG received type=$type title="$title"');

  // If FCM already included a `notification` block, Android shows a system
  // tray alert for normal messages — for CALLS or data-only messages, always
  // raise our full-screen / high-importance local notification!
  if (isCall || message.notification == null) {
    try {
      await Notifications.notifications.showLocalNotification(
        id: Notifications.notifications._notificationIdFromData(data),
        title: title,
        body: body,
        isCall: isCall,
        payload: jsonEncode(data),
      );
    } catch (e) {
      debugPrint('FCM BG showLocalNotification error: $e');
    }
  }
}

class Notifications {
  Notifications._();

  static final Notifications notifications = Notifications._();

  bool _initialized = false;
  bool _localReady = false;
  Map<String, dynamic>? _pendingPayload;

  String? _cachedAccessToken;
  DateTime? _cachedAccessTokenExpiry;
  bool _loggedInvalidKeyHint = false;

  /// Tracks the currently open 1-to-1 chat peer ID or group ID so we don't spam
  /// foreground alerts for the exact conversation the user is already reading.
  String? activeChatPeerId;
  String? activeGroupId;

  int _notificationIdFromData(Map<String, dynamic> data) {
    final key = data['callId']?.toString() ??
        data['groupId']?.toString() ??
        data['senderId']?.toString() ??
        DateTime.now().millisecondsSinceEpoch.toString();
    return key.hashCode & 0x7FFFFFFF;
  }

  Future<void> ensureLocalPluginInitialized() async {
    if (_localReady) return;

    const androidInit = AndroidInitializationSettings(kSmallIcon);
    const initSettings = InitializationSettings(android: androidInit);

    await _localNotifications.initialize(
      initSettings,
      onDidReceiveNotificationResponse: (response) {
        if (response.actionId == kReplyActionId ||
            response.actionId == kMarkReadActionId) {
          handleActionResponse(response);
          return;
        }
        final raw = response.payload;
        if (raw == null || raw.isEmpty) return;
        try {
          final map = Map<String, dynamic>.from(jsonDecode(raw) as Map);
          handleNotificationData(map);
        } catch (e) {
          debugPrint('Notification tap parse error: $e');
        }
      },
      onDidReceiveBackgroundNotificationResponse: notificationTapBackground,
    );

    final androidPlugin =
        _localNotifications.resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
    if (androidPlugin != null) {
      // Remove legacy call channels so the bundled ringtone channel is used.
      for (final oldId in const [
        'incoming_calls',
        'incoming_calls_v2',
      ]) {
        try {
          await androidPlugin.deleteNotificationChannel(oldId);
        } catch (_) {}
      }
      await androidPlugin.createNotificationChannel(_messageChannel);
      await androidPlugin.createNotificationChannel(_callChannel);
      await androidPlugin.requestNotificationsPermission();
    }

    _localReady = true;
  }

  Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;

    try {
      await ensureLocalPluginInitialized();
    } catch (e) {
      debugPrint('Local notifications init error: $e');
    }

    final fcm = FirebaseMessaging.instance;
    try {
      await fcm.setAutoInitEnabled(true);
      await fcm.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
      await fcm.setForegroundNotificationPresentationOptions(
        alert: true,
        badge: true,
        sound: true,
      );
    } catch (e) {
      debugPrint('FCM permission/presentation setup error: $e');
    }

    // Foreground messages & calls
    FirebaseMessaging.onMessage.listen((RemoteMessage message) async {
      final data = message.data;
      final type = data['type']?.toString() ?? 'chat';
      final isCall = type == 'call' || type == 'group_call';

      debugPrint('FCM FG received type=$type data=$data');

      final prefs = ShrHelper();
      if (isCall) {
        if (!await prefs.getCallAlertsEnabled()) return;
        if (CallService.service.isCallScreenOpen) return;
      } else {
        if (!await prefs.getNotificationsEnabled()) return;
      }

      final title = data['title']?.toString() ??
          message.notification?.title ??
          (isCall ? 'Incoming Call' : 'New Message');
      final body = data['body']?.toString() ??
          message.notification?.body ??
          (isCall ? 'Tap to answer' : 'Tap to open');

      await showLocalNotification(
        id: _notificationIdFromData(data),
        title: title,
        body: body,
        isCall: isCall,
        payload: jsonEncode(data),
      );
    });

    // Tapped from background state
    FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
      handleNotificationData(message.data);
    });

    // Tapped from completely closed / killed state
    try {
      final initialMessage = await fcm.getInitialMessage();
      if (initialMessage != null && initialMessage.data.isNotEmpty) {
        _pendingPayload = Map<String, dynamic>.from(initialMessage.data);
      } else {
        final launchDetails =
            await _localNotifications.getNotificationAppLaunchDetails();
        final payload = launchDetails?.notificationResponse?.payload;
        if (launchDetails?.didNotificationLaunchApp == true &&
            payload != null &&
            payload.isNotEmpty) {
          _pendingPayload =
              Map<String, dynamic>.from(jsonDecode(payload) as Map);
        }
      }
    } catch (e) {
      debugPrint('Cold-start notification check error: $e');
    }

    // Keep FCM token synced in Firestore
    await saveCurrentUserToken();
    fcm.onTokenRefresh.listen((newToken) async {
      debugPrint('FCM token refreshed (len=${newToken.length})');
      await _persistToken(newToken);
    });
  }

  /// Called by Home once navigation is ready so cold-start notification taps route cleanly.
  Future<void> consumePendingNotification() async {
    final data = _pendingPayload;
    if (data == null) return;
    _pendingPayload = null;
    await handleNotificationData(data);
  }

  Future<void> showLocalNotification({
    required int id,
    required String title,
    required String body,
    required bool isCall,
    String? payload,
  }) async {
    try {
      await ensureLocalPluginInitialized();

      bool canReply = false;
      if (!isCall && payload != null && payload.isNotEmpty) {
        try {
          final parsed = jsonDecode(payload);
          if (parsed is Map) {
            final t = parsed['type']?.toString() ?? '';
            final senderId = parsed['senderId']?.toString() ?? '';
            final groupId = parsed['groupId']?.toString() ?? '';
            canReply = (t == 'chat' && senderId.isNotEmpty) ||
                (t == 'group_chat' && groupId.isNotEmpty);
          }
        } catch (_) {}
      }

      final actions = canReply
          ? <AndroidNotificationAction>[
              const AndroidNotificationAction(
                kReplyActionId,
                'Reply',
                inputs: <AndroidNotificationActionInput>[
                  AndroidNotificationActionInput(
                    label: 'Type a reply...',
                  ),
                ],
                showsUserInterface: false,
                cancelNotification: true,
              ),
              const AndroidNotificationAction(
                kMarkReadActionId,
                'Mark as read',
                showsUserInterface: false,
                cancelNotification: true,
              ),
            ]
          : null;

      final androidDetails = AndroidNotificationDetails(
        isCall ? kCallChannelId : kMessageChannelId,
        isCall ? 'Incoming Calls' : 'Chat Messages',
        channelDescription: isCall
            ? 'Full-screen ringtone alerts for voice and video calls.'
            : 'Instant alerts for direct and group messages.',
        importance: isCall ? Importance.max : Importance.high,
        priority: isCall ? Priority.max : Priority.high,
        icon: kSmallIcon,
        playSound: true,
        sound: isCall
            ? const RawResourceAndroidNotificationSound(_kRingtoneRawResource)
            : null,
        audioAttributesUsage: isCall
            ? AudioAttributesUsage.notificationRingtone
            : AudioAttributesUsage.notification,
        // FLAG_INSISTENT (4) loops the ringtone & vibration until answered/declined.
        additionalFlags: isCall ? Int32List.fromList([4]) : null,
        onlyAlertOnce: false,
        enableVibration: true,
        vibrationPattern:
            isCall ? Int64List.fromList([0, 900, 500, 900, 500, 900]) : null,
        // Show as a compact heads-up banner first; tapping expands to full screen.
        fullScreenIntent: false,
        ongoing: isCall,
        autoCancel: !isCall,
        visibility: NotificationVisibility.public,
        category: isCall
            ? AndroidNotificationCategory.call
            : AndroidNotificationCategory.message,
        timeoutAfter: isCall ? 60000 : null,
        actions: actions,
      );

      await _localNotifications.show(
        id,
        title,
        body,
        NotificationDetails(android: androidDetails),
        payload: payload,
      );
      debugPrint(
          'Local notification shown id=$id isCall=$isCall title="$title"');
    } catch (e) {
      debugPrint('showLocalNotification FAILED: $e');
    }
  }

  /// Handles inline Direct Reply and Mark as Read actions from the Android
  /// notification shade (works in foreground, background, and killed state).
  Future<void> handleActionResponse(NotificationResponse response) async {
    final raw = response.payload;
    if (raw == null || raw.isEmpty) return;

    Map<String, dynamic> data;
    try {
      data = Map<String, dynamic>.from(jsonDecode(raw) as Map);
    } catch (e) {
      debugPrint('Notification action payload parse error: $e');
      return;
    }

    try {
      WidgetsFlutterBinding.ensureInitialized();
    } catch (_) {}

    try {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
    } catch (_) {}

    User? user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      try {
        user = await FirebaseAuth.instance
            .authStateChanges()
            .first
            .timeout(const Duration(seconds: 4));
      } catch (_) {}
    }

    final fallbackReceiverId = data['receiverId']?.toString().trim() ?? '';
    final myId = user != null
        ? ((user.email?.isNotEmpty ?? false) ? user.email! : user.uid)
        : fallbackReceiverId;

    if (myId.isEmpty) {
      debugPrint(
          'Notification action skipped: no signed-in user or receiverId');
      return;
    }

    final myName = await FireStoreService.service.resolveUserName(
      myId,
      fallbackName: user?.displayName,
    );
    final type = data['type']?.toString() ?? '';
    debugPrint(
      'handleActionResponse: action=${response.actionId} type=$type myId=$myId input="${response.input}"',
    );

    try {
      if (response.actionId == kReplyActionId) {
        final replyText = response.input?.trim() ?? '';
        if (replyText.isEmpty) return;

        if (type == 'chat') {
          final targetId = data['senderId']?.toString() ?? '';
          if (targetId.isEmpty) return;

          await FireStoreService.service.sentChat(
            chatModal: ChatModal(
              msg: replyText,
              sender: myId,
              receiver: targetId,
              time: Timestamp.now(),
              status: 'unseen',
              type: 'text',
            ),
          );

          await sendToUser(
            userId: targetId,
            title: myName,
            body: replyText,
            data: {
              'type': 'chat',
              'senderId': myId,
            },
          );
          debugPrint('Direct reply sent to $targetId');
        } else if (type == 'group_chat') {
          final groupId = data['groupId']?.toString() ?? '';
          if (groupId.isEmpty) return;

          final groupDoc = await FirebaseFirestore.instance
              .collection('Groups')
              .doc(groupId)
              .get();
          final gData = groupDoc.data();
          if (!groupDoc.exists || gData == null) return;
          final group = GroupModel.fromMap(id: groupDoc.id, data: gData);

          await FireStoreService.service.sendGroupMessage(
            groupId: groupId,
            message: GroupMessageModel(
              id: '',
              msg: replyText,
              sender: myId,
              senderName: myName,
              type: 'text',
              time: Timestamp.now(),
              seenBy: [myId],
            ),
          );

          await sendToGroupMembers(
            members: group.members,
            excludeUserId: myId,
            title: group.name,
            body: '$myName: $replyText',
            data: {
              'type': 'group_chat',
              'groupId': group.id,
            },
          );
          debugPrint('Direct group reply sent to ${group.name}');
        }
      } else if (response.actionId == kMarkReadActionId) {
        if (type == 'chat') {
          final otherId = data['senderId']?.toString() ?? '';
          if (otherId.isNotEmpty) {
            final roomId = FireStoreService.service
                .createDocId(sender: myId, receiver: otherId);
            final snap = await FirebaseFirestore.instance
                .collection('Chatroom')
                .doc(roomId)
                .collection('Chats')
                .where('sender', isEqualTo: otherId)
                .get();
            final unseenIds = snap.docs
                .where((d) => d.data()['status']?.toString() != 'seen')
                .map((d) => d.id)
                .toList();
            if (unseenIds.isNotEmpty) {
              await FireStoreService.service.markMessagesAsSeen(
                currentUserId: myId,
                otherUserId: otherId,
                messageIds: unseenIds,
              );
            }
          }
        }
      }
    } catch (e) {
      debugPrint('handleActionResponse error: $e');
    } finally {
      if (response.id != null) {
        try {
          await _localNotifications.cancel(response.id!);
        } catch (_) {}
      }
    }
  }

  /// Plays the bundled looping call ringtone directly via native MediaPlayer
  /// (works reliably in foreground even if ColorOS/OEM mutes notification audio
  /// or user uses an external MP3 system ringtone).
  Future<bool> startCallRingtone() async {
    try {
      final ok = await _ringtoneChannel.invokeMethod<bool>('start');
      return ok == true;
    } catch (e) {
      debugPrint('startCallRingtone error: $e');
      return false;
    }
  }

  Future<void> stopCallRingtone() async {
    try {
      await _ringtoneChannel.invokeMethod<void>('stop');
    } catch (_) {}
  }

  Future<void> cancelCallNotification(String callId) async {
    try {
      await ensureLocalPluginInitialized();
      await _localNotifications.cancel(callId.hashCode & 0x7FFFFFFF);
    } catch (_) {}
  }

  Future<void> handleNotificationData(Map<String, dynamic> data) async {
    final type = data['type']?.toString() ?? '';
    final fs = FirebaseFirestore.instance;

    try {
      if (type == 'call') {
        final callId = data['callId']?.toString() ?? '';
        if (callId.isEmpty) return;
        final doc = await fs.collection('Calls').doc(callId).get();
        final map = doc.data();
        if (!doc.exists || map == null) return;
        final call = CallModel.fromMap(doc.id, map);
        if (call.status == 'ringing') {
          Get.to(() => IncomingCallScreen(call: call));
        } else {
          await cancelCallNotification(callId);
        }
      } else if (type == 'group_call') {
        final callId = data['callId']?.toString() ?? '';
        if (callId.isEmpty) return;
        final doc = await fs.collection('GroupCalls').doc(callId).get();
        final map = doc.data();
        if (!doc.exists || map == null) return;
        final call = GroupCallModel.fromMap(doc.id, map);
        if (call.status == 'active') {
          Get.to(() => IncomingGroupCallScreen(call: call));
        } else {
          await cancelCallNotification(callId);
        }
      } else if (type == 'chat') {
        final senderId = data['senderId']?.toString() ?? '';
        if (senderId.isEmpty) return;
        final doc = await fs.collection('Users').doc(senderId).get();
        final map = doc.data();
        if (map == null) return;
        final user = UserModel.fromMap(data: map);
        Get.toNamed(Routes.chat, arguments: user);
      } else if (type == 'group_chat') {
        final groupId = data['groupId']?.toString() ?? '';
        if (groupId.isEmpty) return;
        final doc = await fs.collection('Groups').doc(groupId).get();
        final map = doc.data();
        if (!doc.exists || map == null) return;
        final group = GroupModel.fromMap(id: doc.id, data: map);
        Get.to(() => GroupChatScreen(group: group));
      }
    } catch (e) {
      debugPrint('Notification navigation error: $e');
    }
  }

  Future<void> saveCurrentUserToken() async {
    try {
      final token = await FirebaseMessaging.instance.getToken();
      if (token != null && token.isNotEmpty) {
        debugPrint('FCM token fetched (len=${token.length})');
        await _persistToken(token);
      } else {
        debugPrint('FCM token is null/empty!');
      }
    } catch (e) {
      debugPrint('saveCurrentUserToken error: $e');
    }
  }

  Future<void> _persistToken(String token) async {
    final user = AuthService.authServices.currentUser;
    if (user == null || token.isEmpty) return;
    final docId = (user.email?.isNotEmpty ?? false) ? user.email! : user.uid;
    if (docId.isEmpty) return;
    try {
      await FirebaseFirestore.instance.collection('Users').doc(docId).set(
        {'token': token},
        SetOptions(merge: true),
      );
      debugPrint('FCM token saved for $docId');
    } catch (e) {
      debugPrint('_persistToken error: $e');
    }
  }

  Future<String> getAccessToken() async {
    final now = DateTime.now().toUtc();
    if (_cachedAccessToken != null &&
        _cachedAccessTokenExpiry != null &&
        now.isBefore(_cachedAccessTokenExpiry!)) {
      return _cachedAccessToken!;
    }

    const jsonPath = "assets/json/notification.json";
    final json = await rootBundle.loadString(jsonPath);
    final accountCredential = ServiceAccountCredentials.fromJson(json);
    const scopes = ["https://www.googleapis.com/auth/firebase.messaging"];
    final client = await clientViaServiceAccount(accountCredential, scopes);
    try {
      _cachedAccessToken = client.credentials.accessToken.data;
      _cachedAccessTokenExpiry = client.credentials.accessToken.expiry
          .subtract(const Duration(minutes: 2));
      return _cachedAccessToken!;
    } finally {
      client.close();
    }
  }

  /// Sends a high-priority FCM v1 push notification so messages and incoming
  /// calls wake the device even when the app is in the background or closed.
  Future<void> sendNotification({
    required String title,
    required String body,
    required String token,
    bool isCall = false,
    Map<String, String>? data,
  }) async {
    if (token.trim().isEmpty) {
      debugPrint('sendNotification skipped: empty token');
      return;
    }

    String accessToken;
    try {
      accessToken = await getAccessToken();
    } catch (e) {
      final msg = e.toString();
      if (msg.contains('invalid_grant') && !_loggedInvalidKeyHint) {
        _loggedInvalidKeyHint = true;
        debugPrint(
          'CRITICAL FCM ERROR: assets/json/notification.json key is INVALID/REVOKED (invalid_grant: Invalid JWT Signature). '
          'Download a new private key from Firebase Console -> Project Settings -> Service accounts -> Generate new private key '
          'and replace assets/json/notification.json!',
        );
      } else {
        debugPrint('FCM getAccessToken error: $e');
      }
      return;
    }

    const api =
        "https://fcm.googleapis.com/v1/projects/chat-app-9b674/messages:send";

    final mergedData = <String, String>{
      'click_action': 'FLUTTER_NOTIFICATION_CLICK',
      'title': title,
      'body': body,
      'type': isCall ? 'call' : 'chat',
      ...?data,
    };

    final Map<String, dynamic> myBody = {
      'message': {
        'token': token,
        // Include BOTH `notification` (so Google Play Services wakes even a
        // swiped-closed / killed OPPO or Android 14–16 app instantaneously and
        // plays `call_ringtone.wav` on `incoming_calls_v3`) AND `data` (so
        // foreground & background handlers can attach Direct Reply / looping).
        'notification': {
          'title': title,
          'body': body,
        },
        'data': mergedData,
        'android': {
          'priority': 'HIGH',
          'ttl': isCall ? '60s' : '86400s',
          'notification': {
            'channel_id': isCall ? kCallChannelId : kMessageChannelId,
            if (isCall)
              'sound': _kRingtoneRawResource
            else
              'default_sound': true,
            'notification_priority': isCall ? 'PRIORITY_MAX' : 'PRIORITY_HIGH',
            'visibility': 'PUBLIC',
            'default_vibrate_timings': true,
            'icon': kSmallIcon,
            if (isCall && (data?['callId']?.isNotEmpty ?? false))
              'tag': data!['callId'],
          },
        },
        'apns': {
          'headers': {'apns-priority': '10'},
          'payload': {
            'aps': {
              'alert': {'title': title, 'body': body},
              'sound': 'default',
              'content-available': 1,
            },
          },
        },
      },
    };

    final res = await http.post(
      Uri.parse(api),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $accessToken',
      },
      body: jsonEncode(myBody),
    );

    debugPrint("FCM Status Code : ${res.statusCode}");
    if (res.statusCode != 200) {
      debugPrint("FCM Error : ${res.body}");
      if (res.statusCode == 401) {
        _cachedAccessToken = null;
        _cachedAccessTokenExpiry = null;
      }
    }
  }

  /// Looks up the recipient's latest FCM token from Firestore and sends push.
  Future<void> sendToUser({
    required String userId,
    required String title,
    required String body,
    bool isCall = false,
    Map<String, String>? data,
  }) async {
    if (userId.trim().isEmpty) return;
    try {
      final fs = FirebaseFirestore.instance;
      String token = '';

      final doc = await fs.collection('Users').doc(userId).get();
      token = doc.data()?['token']?.toString().trim() ?? '';

      if (token.isEmpty) {
        final lower = userId.toLowerCase();
        final byEmail = await fs
            .collection('Users')
            .where('email', isEqualTo: lower)
            .limit(1)
            .get();
        if (byEmail.docs.isNotEmpty) {
          token = byEmail.docs.first.data()['token']?.toString().trim() ?? '';
        }
      }

      if (token.isEmpty) {
        debugPrint('sendToUser: no FCM token found for "$userId"');
        return;
      }

      final enrichedData = <String, String>{
        ...?data,
        'receiverId': userId,
      };

      await sendNotification(
        title: title,
        body: body,
        token: token,
        isCall: isCall,
        data: enrichedData,
      );
    } catch (e) {
      debugPrint('sendToUser error: $e');
    }
  }

  /// Sends push notifications to every group member except the sender.
  Future<void> sendToGroupMembers({
    required List<String> members,
    required String excludeUserId,
    required String title,
    required String body,
    bool isCall = false,
    Map<String, String>? data,
  }) async {
    final targets = members.where((id) => id != excludeUserId).toList();
    await Future.wait(
      targets.map(
        (memberId) => sendToUser(
          userId: memberId,
          title: title,
          body: body,
          isCall: isCall,
          data: data,
        ),
      ),
    );
  }
}
