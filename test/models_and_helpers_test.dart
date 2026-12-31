import 'package:chat_app/helper/context_extensions.dart';
import 'package:chat_app/helper/extension.dart';
import 'package:chat_app/models/call_model.dart';
import 'package:chat_app/models/chat_model.dart';
import 'package:chat_app/models/group_call_model.dart';
import 'package:chat_app/models/group_model.dart';
import 'package:chat_app/models/user_model.dart';
import 'package:chat_app/services/firestore_service.dart';
import 'package:chat_app/theme/app_theme.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('UserModel security & serialization', () {
    test('toMap never persists plaintext password', () {
      final user = UserModel(
        uid: 'u1',
        name: 'Dhruv',
        email: 'dhruv@example.com',
        phone: '9876543210',
        password: 'super-secret-password',
        image: '',
        token: 'fcm_tok',
      );

      final map = user.toMap;
      expect(map.containsKey('password'), isFalse);
      expect(map['name'], 'Dhruv');
      expect(map['phone'], '9876543210');
    });

    test('fromMap strips legacy password field safely', () {
      final user = UserModel.fromMap(data: {
        'uid': 'u2',
        'name': 'Krisha',
        'email': 'krisha@example.com',
        'password': 'old-plaintext-value',
      });

      expect(user.password, isEmpty);
      expect(user.phone, isEmpty);
      expect(user.name, 'Krisha');
    });
  });

  group('ChatModal serialization', () {
    test('defaults to text type and unseen status', () {
      final now = Timestamp.fromDate(DateTime(2026, 12, 31, 10, 0));
      final model = ChatModal.fromMap(data: {
        'msg': 'Hello',
        'sender': 'a@example.com',
        'receiver': 'b@example.com',
        'time': now,
      });

      expect(model.type, 'text');
      expect(model.status, 'unseen');
      expect(model.isEdited, isFalse);
      expect(model.isPinned, isFalse);
      expect(model.isStarred, isFalse);
      expect(model.expiresAt, isNull);
    });

    test('serializes isStarred and expiresAt for disappearing messages', () {
      final now = Timestamp.fromDate(DateTime(2026, 12, 31, 10, 0));
      final expires = Timestamp.fromDate(DateTime(2027, 1, 1, 10, 0));
      final model = ChatModal.fromMap(data: {
        'msg': 'Secret note',
        'sender': 'a@example.com',
        'receiver': 'b@example.com',
        'time': now,
        'isStarred': true,
        'expiresAt': expires,
      });

      expect(model.isStarred, isTrue);
      expect(model.expiresAt, expires);
      expect(model.toMap['isStarred'], isTrue);
      expect(model.toMap['expiresAt'], expires);
    });
  });

  group('CallModel & GroupCallModel', () {
    test('CallModel preserves videoRequest metadata', () {
      final now = Timestamp.fromDate(DateTime(2026, 12, 31, 11, 0));
      final call = CallModel.fromMap('c1', {
        'callerId': 'a@example.com',
        'callerName': 'Alice',
        'receiverId': 'b@example.com',
        'receiverName': 'Bob',
        'isVideo': false,
        'status': 'accepted',
        'createdAt': now,
        'videoRequest': {'from': 'a@example.com', 'status': 'pending'},
      });

      expect(call.videoRequest?['status'], 'pending');
      expect(call.toMap['videoRequest'], isNotNull);
    });

    test('GroupCallModel parses endedAt timestamp', () {
      final start = Timestamp.fromDate(DateTime(2026, 12, 31, 12, 0));
      final end = Timestamp.fromDate(DateTime(2026, 12, 31, 12, 5));
      final gc = GroupCallModel.fromMap('g1', {
        'groupId': 'grp1',
        'groupName': 'Team',
        'hostId': 'a@example.com',
        'hostName': 'Alice',
        'isVideo': true,
        'status': 'ended',
        'createdAt': start,
        'endedAt': end,
      });

      expect(gc.endedAt, end);
      expect(gc.toMap['endedAt'], end);
    });
  });

  group('GroupModel', () {
    test('parses memberNames map safely', () {
      final g = GroupModel.fromMap(id: 'grp1', data: {
        'name': 'Friends',
        'createdBy': 'a@example.com',
        'admins': ['a@example.com'],
        'members': ['a@example.com', 'b@example.com'],
        'memberNames': {'a@example.com': 'Alice'},
      });

      expect(g.memberNames['a@example.com'], 'Alice');
      expect(g.members.length, 2);
    });

    test('permission defaults and pending join requests round-trip cleanly',
        () {
      final defaults = GroupModel.fromMap(id: 'grp_def', data: {
        'name': 'Default Group',
        'createdBy': 'a@example.com',
      });
      expect(defaults.onlyAdminsCanSend, isFalse);
      expect(defaults.onlyAdminsCanEditInfo, isTrue);
      expect(defaults.allowMembersToAdd, isFalse);
      expect(defaults.allowJoinByLink, isTrue);
      expect(defaults.requireAdminApproval, isFalse);
      expect(defaults.pendingRequests, isEmpty);

      final custom = GroupModel.fromMap(id: 'grp_adm', data: {
        'name': 'Admin Group',
        'createdBy': 'a@example.com',
        'onlyAdminsCanSend': true,
        'onlyAdminsCanEditInfo': false,
        'allowMembersToAdd': true,
        'allowJoinByLink': false,
        'requireAdminApproval': true,
        'pendingRequests': ['c@example.com'],
        'pendingRequestNames': {'c@example.com': 'Charlie'},
      });

      final serialized = custom.toMap;
      expect(serialized['onlyAdminsCanSend'], isTrue);
      expect(serialized['onlyAdminsCanEditInfo'], isFalse);
      expect(serialized['allowMembersToAdd'], isTrue);
      expect(serialized['allowJoinByLink'], isFalse);
      expect(serialized['requireAdminApproval'], isTrue);
      expect(serialized['pendingRequests'], ['c@example.com']);
      expect(serialized['pendingRequestNames']['c@example.com'], 'Charlie');
    });
  });

  group('Display name & email helpers', () {
    test('formatDisplayName never exposes @domain email addresses', () {
      expect(
        FireStoreService.formatDisplayName('Dhruv Bhalani',
            fallbackId: 'dhruv@gmail.com'),
        'Dhruv Bhalani',
      );
      expect(
        FireStoreService.formatDisplayName('krisha123@gmail.com'),
        'krisha123',
      );
      expect(
        FireStoreService.formatDisplayName('', fallbackId: 'bob@example.com'),
        'bob',
      );
      expect(FireStoreService.formatDisplayName(''), 'User');
    });

    test('isVerifyEmail validates email format accurately', () {
      expect('user@example.com'.isVerifyEmail(), isTrue);
      expect('not-an-email'.isVerifyEmail(), isFalse);
      expect('bad@'.isVerifyEmail(), isFalse);
    });
  });

  group('ResponsiveSizeExtensions', () {
    testWidgets('scales cleanly on small phone (320px) and caps on tablet',
        (WidgetTester tester) async {
      late double smallFont;
      late double smallPad;
      late double baseFont;
      late double tabletPad;

      await tester.pumpWidget(
        MaterialApp(
          home: Column(
            children: [
              MediaQuery(
                data: const MediaQueryData(size: Size(320, 640)),
                child: Builder(builder: (ctx) {
                  smallFont = ctx.responsiveFontSize(16);
                  smallPad = ctx.responsiveSize(20);
                  return const SizedBox.shrink();
                }),
              ),
              MediaQuery(
                data: const MediaQueryData(size: Size(430, 932)),
                child: Builder(builder: (ctx) {
                  baseFont = ctx.responsiveFontSize(16);
                  return const SizedBox.shrink();
                }),
              ),
              MediaQuery(
                data: const MediaQueryData(size: Size(1024, 1366)),
                child: Builder(builder: (ctx) {
                  tabletPad = ctx.responsiveSize(20);
                  return const SizedBox.shrink();
                }),
              ),
            ],
          ),
        ),
      );

      expect(baseFont, 16);
      expect(smallFont, lessThan(16));
      expect(smallPad, lessThan(20));
      expect(tabletPad, 28); // capped at size + 8
    });
  });

  group('ChatScreenPalette', () {
    test('every wallpaper preset returns distinct outgoing bubble colors', () {
      final darkBubbles = ChatWallpaper.presets
          .map((w) =>
              ChatScreenPalette.forPreset(w.id, isDark: true).outgoingBubble)
          .toSet();
      final lightBubbles = ChatWallpaper.presets
          .map((w) =>
              ChatScreenPalette.forPreset(w.id, isDark: false).outgoingBubble)
          .toSet();
      expect(darkBubbles.length, ChatWallpaper.presets.length);
      expect(lightBubbles.length, ChatWallpaper.presets.length);
    });

    test('fromSeed produces high-contrast palettes for dark and light modes',
        () {
      const seed = Color(0xFFE11D48);
      final dark = ChatScreenPalette.fromSeed(seed, isDark: true);
      final light = ChatScreenPalette.fromSeed(seed, isDark: false);

      expect(dark.outgoingBubble, isNot(equals(light.outgoingBubble)));
      expect(dark.appBarBg.computeLuminance(), lessThan(0.15));
      expect(light.appBarBg.computeLuminance(), greaterThan(0.75));
      expect(dark.seenTick, isNot(equals(dark.outgoingMeta)));
    });
  });
}
