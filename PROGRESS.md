# Production Upgrade Progress (`chat_app`)

## Completed
- [x] **Step 1 — Full Project Audit**: Inspected `pubspec.yaml`, folder structure, Firebase config, Auth, Firestore, WebRTC, Notifications, Android/iOS configs, Git secret tracking, and baseline `flutter analyze` / `flutter test`.
- [x] **Phase 1 — Security & Auth Hardening**:
  - Removed plaintext `password` persistence from `UserModel.toMap` and `RegisterController`.
  - Fixed `'Week-password'` typo → `'weak-password'` and improved FirebaseAuth error messages in `lib/services/euth_service.dart`.
  - Added `sendPasswordResetEmail`, `sendEmailVerification`, and `deleteCurrentAccount` in `AuthService`.
  - Wired **Forgot Password?** dialog (`_ForgotPasswordDialog`) in `lib/screens/auth/loginScreen/view/loginscreen.dart`.
  - Removed commented hardcoded Imgur `Client-ID` from `lib/services/api_service.dart`.
  - Added production-grade `firestore.rules` and `storage.rules`.
  - Updated `.gitignore` to exclude `assets/json/notification.json`, `android/key.properties`, `*.jks`, `*.keystore`, and `*~` backup files.
  - Added global error handling (`FlutterError.onError`, `PlatformDispatcher.instance.onError`), Firestore offline persistence, and removed raw FCM token logging in `lib/main.dart`.
- [x] **Phase 2 — Data Safety & Automated Tests**:
  - Added chunked 400-document batch delete helper `_deleteDocsInChunks` for `clearChatHistory` and `deleteGroup` in `lib/services/firestore_service.dart`.
  - Added `deleteUserDocument(userId)` for clean account deletion.
  - Replaced broken counter `test/widget_test.dart` with Aurora UI widget tests.
  - Added `test/models_and_helpers_test.dart` covering `UserModel` password stripping, `ChatModal`, `CallModel` (`videoRequest`), `GroupCallModel` (`endedAt`), `GroupModel`, `formatDisplayName`, email validation, and `ResponsiveSizeExtensions`.
- [x] **Phase 3 — Store Compliance & Release Config**:
  - Added in-app **Delete Account** button + confirmation + fresh-session check in `lib/screens/settings/view/settings_screen.dart`.
  - Updated `android/app/build.gradle` to load `android/key.properties` for release signing + wired `android/app/proguard-rules.pro`.
  - Created `android/key.properties.example`.
  - Added `android:enableOnBackInvokedCallback="true"` in `android/app/src/main/AndroidManifest.xml`.
  - Added Camera, Microphone, Photo Library usage descriptions and `UIBackgroundModes` in `ios/Runner/Info.plist`.
- [x] **Phase 4 — Performance & UX Polish**:
  - Added 250ms search debounce in `lib/screens/home/view/home.dart` and fixed Call History button tooltip.

## Pending / Manual Console Steps
- [ ] **Rotate Firebase Admin SDK Key** and remove `assets/json/notification.json` from Git history (`git rm --cached assets/json/notification.json`), then move FCM sending to **Firebase Cloud Functions**.
- [ ] Deploy `firestore.rules` & `storage.rules` via Firebase CLI (`firebase deploy --only firestore:rules,storage`).
- [ ] Generate real Android release keystore & create `android/key.properties`; replace `applicationId` (`com.example.chat_app`) with unique Play Store ID and register it in Firebase Console.
- [ ] Remove unused packages (`flutter_screenutil`, `toastification`, `url_launcher`) after confirming they won't be needed.
- [ ] Add `GoogleService-Info.plist` + **Sign in with Apple** if releasing on iOS.
- [ ] Optional future upgrades: Firebase Storage migration (replace base64 images), TURN relay server (Metered/Coturn), Crashlytics/Analytics/App Check/Remote Config, pagination & denormalized unread counts on Home, multi-language localization.

## Decisions
- Kept existing **GetX** state management & folder layout to avoid unnecessary rewrites.
- Preserved all existing app features (1-to-1 chat, group chat, group calls, call history, live voice→video upgrade, Direct Reply, built-in ringtone, Light/Dark Aurora theme, responsive sizing).
- Kept `minifyEnabled false` in `android/app/build.gradle` until release R8 testing is completed on a physical device.
