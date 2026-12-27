<p align="center">
  <img src="assets/image/logo.png" width="120" alt="Chat App Logo" />
</p>

<h1 align="center">Chat App</h1>

<p align="center">
  <strong>Modern Real-Time Flutter Chat & Calling App with Aurora UI, WebRTC Calls, Group Chat, Direct Reply Notifications & Full Responsive Design.</strong>
</p>

<p align="center">
  <img src="https://img.shields.io/badge/Flutter-3.x-02569B?logo=flutter&logoColor=white" alt="Flutter" />
  <img src="https://img.shields.io/badge/Firebase-Auth%20%7C%20Firestore%20%7C%20FCM%20v1-FFCA28?logo=firebase&logoColor=black" alt="Firebase" />
  <img src="https://img.shields.io/badge/WebRTC-Voice%20%26%20Video%20Calls-00E5B4?logo=webrtc&logoColor=black" alt="WebRTC" />
  <img src="https://img.shields.io/badge/State-GetX-7C6BFF" alt="GetX" />
  <img src="https://img.shields.io/badge/Theme-Light%20%26%20Dark%20Aurora-19C3FF" alt="Theme" />
</p>

---

## 🎥 App Demo Video

> Watch the full walkthrough showcasing onboarding, authentication, home feed, messaging, message actions, info, and calling:

- **[▶️ Watch Full Demo Video (`screenshots/app_demo.mp4`)](screenshots/app_demo.mp4)**

---

## ✨ Key Features

### 🔐 Authentication & Onboarding
- Animated **Splash Screen** with automatic startup permission batching (`notifications`, `camera`, `microphone`, `photos`, `bluetoothConnect`, `storage`).
- Two-slide **Welcome / Onboarding** flow powered by `introduction_screen`.
- Multiple sign-in options: **Email & Password** (stores validated **Phone Number** in Firestore), **Google**, **Facebook**, **GitHub**, and **Guest (Anonymous)** login.
- Smart `SetOptions(merge: true)` profile preservation so existing **name**, **phone**, and **avatar** are never overwritten on social re-login.

### 💬 1-to-1 Real-Time Messaging
- Live **Cloud Firestore** messaging with **Text** and **Camera / Gallery Photo** sharing.
- **Double-tick Read Receipts** with live relative seen time (`Seen 2 min ago`, etc.).
- **Rich Message Actions**: Quick emoji reaction popup, **Reply** (with auto-scroll & highlight), **Edit**, **Copy**, **Cut**, **Forward**, **Pin/Unpin banner**, **Delete**, and **Message Info**.
- **In-Chat Call Cards**: Voice, video, missed, declined, and ongoing calls appear directly inside the chat timeline with duration (`MM:SS`) and 1-tap callback!
- **Home Feed Unread Alerts**: Glowing unread badges (`1`–`99+`), last message preview (`You: ...`, `📷 Photo`, `📞 Missed voice call`), relative timestamps, search, and `All | Chats | Groups` filter chips.
- **User Profile Info Screen**: Hero zoomable avatar, live Name / Email / Phone with copy actions, quick Message / Voice / Video pills, stats, shared media gallery, and Clear Chat History.

### 👥 Full Group Chatting & Group Calls
- **Create Group** with custom **Group Photo** (Camera / Gallery), name, description, and searchable multi-select member picker.
- **All-Member Read Receipts**: Double tick turns active **only when every active group member** has seen the message (Message Info shows `Seen by X/Y`).
- Color-coded sender names, replies, edits, pins, stacked emoji reactions, forwarding, photos, and delete.
- **Group Info Screen**: Editable group avatar, description, Group ID copy & **Send Invite**, admin controls (add/remove members, leave/delete group), pinned preview, and shared media gallery.
- **Join Group by ID**: Paste a raw Group ID or full invite message directly from Home (`# Join ID`) or Navigation Drawer to join instantly.
- **Group Voice & Video Calls**: Multi-peer WebRTC mesh calling with responsive participant grid, mute/speaker/camera/switch controls, participants sheet, and live **Active Call Join Banner**.

### 📞 Voice, Video Calling & Call History
- **1-to-1 WebRTC P2P Calling** with Google + Cloudflare STUN servers, pre-allocated ICE candidate pool, and **automatic ICE restart recovery** (no abrupt ~15s disconnects!).
- **Live Voice → Video Upgrade**: Switch an active voice call into a video call with a single tap — sends an in-call Accept/Decline dialog without dropping the call.
- **Continuous Built-in Ringtone**: Bundled `call_ringtone.wav` with native looping `MediaPlayer` + vibration in foreground and `incoming_calls_v3` channel in background/killed state.
- **Call History Screen** (accessible from Home top bar & Drawer):
  - Unified real-time feed of **1-to-1** and **Group** calls sorted newest-first with date headers (`Today`, `Yesterday`, date).
  - Filter chips: **`All` | `Missed` | `Voice` | `Video` | `Groups`**.
  - Duration (`MM:SS`), incoming/outgoing/missed/declined/live status indicators, 1-tap callback/rejoin, details bottom sheet, swipe-to-delete, and Clear All (per-user `hiddenBy` so peers keep their history).

### 🔔 Smart Notifications (Foreground, Background & Killed State)
- **FCM HTTP v1** hybrid high-priority delivery (`notification` + `android.notification` + `data`) so alerts wake even killed/closed devices (including OEMs like OPPO ColorOS).
- **Direct Reply & Mark as Read**: Reply to 1-to-1 and group messages straight from the Android notification shade without opening the app (`notificationTapBackground` with `WidgetsFlutterBinding` + auth hydration + `receiverId` fallback).
- **Real Usernames Everywhere**: Cached `FireStoreService.resolveUserName` & `formatDisplayName` ensure **no raw email addresses** ever appear in notifications, Direct Reply, call screens, or call history.
- **Live In-App Alerts**: Instant local notifications for incoming calls, missed calls, declined/cut calls, and unread messages.
- **Deep-Link Tap Routing**: Cold-start and background notification taps route straight to the matching chat, group, or incoming call screen.

### 🎨 Settings, Aurora Themes & Responsive UI
- **Light (`Daylight Aurora`) & Dark (`Midnight Aurora`)** live theme switcher persisted via `SharedPreferences`.
- Profile editor (Name & Phone → Firestore + Firebase Auth), account details sheet, **Message Text Size** (`Small` / `Normal` / `Large`), **Read Receipts**, **Last Seen Status**, **Enter to Send**, **Auto-download Media**, **Push Notifications**, **Call Sound & Alerts**, **Clear All Cache** (image cache + temp files without wiping login), **App Permissions** shortcut, Help, Privacy, About, and Logout.
- **Fully Responsive UI**: Built with `context.responsiveSize()` and `context.responsiveFontSize()` tuned for small phones (`320px+`) up to wide displays, plus explicit `Color(0x...)` color definitions throughout.

---

## 📱 Screenshots

### Onboarding & Authentication
| Splash Screen | Welcome 1 | Welcome 2 | Login | Register |
| :---: | :---: | :---: | :---: | :---: |
| <img src="screenshots/splash_screen.png" width="160" alt="Splash" /> | <img src="screenshots/welcome_screen_1.png" width="160" alt="Welcome 1" /> | <img src="screenshots/welcome_screen_2.png" width="160" alt="Welcome 2" /> | <img src="screenshots/login_screen.png" width="160" alt="Login" /> | <img src="screenshots/register_screen.png" width="160" alt="Register" /> |

### Home, Navigation & Chat
| Home Feed | Drawer Menu | Chat Screen | Voice Call |
| :---: | :---: | :---: | :---: |
| <img src="screenshots/home_screen.png" width="180" alt="Home" /> | <img src="screenshots/drawer_screen.png" width="180" alt="Drawer" /> | <img src="screenshots/chat_screen.png" width="180" alt="Chat" /> | <img src="screenshots/voice_call_screen.png" width="180" alt="Voice Call" /> |

### Message Actions & Controls
| Quick Emoji Popup | More Actions Sheet | Edit Message | Forward Sheet | Message Info |
| :---: | :---: | :---: | :---: | :---: |
| <img src="screenshots/message_popup.png" width="160" alt="Popup" /> | <img src="screenshots/more_actions.png" width="160" alt="More Actions" /> | <img src="screenshots/edit_message.png" width="160" alt="Edit Message" /> | <img src="screenshots/forward_sheet.png" width="160" alt="Forward Sheet" /> | <img src="screenshots/message_info.png" width="160" alt="Message Info" /> |

---

## 🧭 App Flow

```mermaid
flowchart LR
    Splash["Splash & Permissions"] -->|New User| Welcome["Welcome Slides"]
    Splash -->|Signed In| Home["Home (All / Chats / Groups)"]
    Welcome --> Auth["Login / Register"]
    Auth --> Home
    Home --> Chat["1-to-1 Chat & Call Cards"]
    Home --> Group["Group Chat & Join by ID"]
    Home --> CallHistory["Call History"]
    Home --> Settings["Settings & Theme"]
    Chat --> Profile["User Profile Info"]
    Chat --> Call["Voice / Video Call\n(Live Upgrade)"]
    Group --> GroupInfo["Group Info & Admin"]
    Group --> GroupCall["Group Mesh Call"]
    Call --> CallHistory
    GroupCall --> CallHistory
```

---

## 🗂️ Project Structure

```text
lib/
├── main.dart                                  # Firebase init, FCM background handler, theme loader
├── firebase_options.dart                      # Generated Firebase configuration
├── routes/
│   └── routes.dart                            # GetX named routes
├── theme/
│   └── app_theme.dart                         # Daylight/Midnight Aurora theme & reusable widgets
├── helper/
│   ├── context_extensions.dart                # responsiveSize(), responsiveFontSize(), screen helpers
│   ├── extension.dart                         # Email validation extension
│   ├── extentions.dart                        # SizedBox int shorthand
│   └── sher_helper.dart                       # SharedPreferences (theme, privacy, notifications)
├── models/
│   ├── user_model.dart
│   ├── chat_model.dart
│   ├── call_model.dart                        # Includes videoRequest upgrade signaling
│   ├── group_model.dart                       # GroupModel & GroupMessageModel
│   └── group_call_model.dart                  # Includes endedAt for call duration
├── controllers/
│   ├── chat_controller.dart
│   ├── home_controller.dart
│   ├── login_controller.dart
│   └── register_controller.dart
├── services/
│   ├── api_service.dart
│   ├── euth_service.dart                      # Firebase, Google, Facebook, GitHub, Guest Auth
│   ├── firestore_service.dart                 # Users, chats, groups, join by ID, username cache
│   ├── call_service.dart                      # 1-to-1 WebRTC signaling, in-chat call logs, history
│   ├── group_call_service.dart                # Multi-peer WebRTC mesh signaling & history
│   ├── notification.dart                      # Non-looping startup permission requests
│   └── notification_service.dart              # FCM v1, channels, Direct Reply, ringtone bridge
└── screens/
    ├── splash/splashscreen.dart
    ├── welcome/welcome.dart
    ├── auth/
    │   ├── loginScreen/view/loginscreen.dart
    │   └── register_screen/view/register_screen.dart
    ├── home/view/home.dart
    ├── chat/
    │   ├── view/chat.dart
    │   └── widgets/chat_action_sheet.dart
    ├── group/view/
    │   ├── create_group_screen.dart
    │   ├── group_chat_screen.dart
    │   ├── group_info_screen.dart
    │   ├── group_call_screen.dart
    │   └── incoming_group_call_screen.dart
    ├── call/
    │   ├── call_screen.dart                   # Voice/Video call + live Voice→Video switch
    │   ├── incoming_call_screen.dart
    │   └── call_history_screen.dart
    ├── profile/view/user_profile_screen.dart
    └── settings/view/settings_screen.dart
```

---

## 🗄️ Firestore Collections

| Collection | Purpose |
| :--- | :--- |
| `Users/{email_or_uid}` | `uid`, `name`, `email`, `phone`, `image`, `token` |
| `Chatroom/{sorted_a_b}/Chats` | Text, photo & `type: 'call'` cards, `seenAt`, `isEdited`, `isPinned`, `replyMessage`, `reaction` |
| `Groups/{groupId}` | `name`, `description`, `image`, `createdBy`, `admins`, `members`, `memberNames`, `lastMessage*` |
| `Groups/{groupId}/Messages` | Group messages with `seenBy` array for all-member double ticks |
| `Calls/{callId}` | 1-to-1 WebRTC signaling, `offer`, `answer`, `status`, `answeredAt`, `endedAt`, `videoRequest`, `hiddenBy` |
| `GroupCalls/{callId}` | Group mesh calls, `participants`, `invitedMembers`, `status`, `createdAt`, `endedAt`, `hiddenBy` |

> All queries are designed as **single-field queries** with client-side sorting/filtering to avoid composite index errors.

---

## 📦 Main Packages

| Package | Version | Role |
| :--- | :--- | :--- |
| `firebase_core` | `^3.10.0` | Firebase initialization |
| `firebase_auth` | `^5.4.0` | Email & social authentication |
| `cloud_firestore` | `^5.6.2` | Real-time database for chats, groups & calls |
| `firebase_messaging` | `^15.2.2` | FCM push notifications (foreground, background, killed) |
| `flutter_local_notifications` | `^18.0.1` | High/Max channels, bundled ringtone & Direct Reply |
| `googleapis_auth` | `^1.6.0` | OAuth2 authentication for FCM HTTP v1 |
| `flutter_webrtc` | `^1.8.0` | 1-to-1 & multi-peer group voice/video calls |
| `get` | `^4.7.2` | Routing, state & theme switching |
| `chatview` | `^2.4.0` | Rich 1-to-1 chat UI & custom call cards |
| `image_picker` | `^1.2.4` | Camera & gallery image sharing |
| `permission_handler` | `^11.3.1` | Runtime permissions management |
| `shared_preferences` | `^2.3.2` | Theme, read receipts & notification settings |
| `google_sign_in` | `^6.2.2` | Google Sign-In integration |
| `introduction_screen` | `^3.1.14` | Onboarding slides |
| `flutter_launcher_icons` | `^0.14.3` | Android & iOS launcher icon generation |

---

## 🚀 Getting Started

### Prerequisites
- Flutter SDK (`>= 3.5.4`)
- Android Studio / VS Code
- Firebase Project with **Authentication**, **Cloud Firestore**, and **Cloud Messaging (FCM v1)** enabled

### Setup Steps
1. **Install dependencies:**
   ```bash
   flutter pub get
   ```
2. **Add Firebase config files:**
   - Place `google-services.json` in `android/app/google-services.json`
   - Generate a fresh **Firebase Admin SDK private key** from **Firebase Console → Project Settings → Service accounts → Generate new private key** and save it as:
     ```text
     assets/json/notification.json
     ```
     > **Security Note:** Never commit your real `notification.json` service account private key to a public repository.
3. **Add Android SHA-1 / SHA-256** fingerprints in Firebase Console for Google Sign-In.
4. **Run the app:**
   ```bash
   flutter run
   ```
5. **Android Background Notifications Tip (OPPO / Realme / OnePlus):**
   - Enable **Settings → Apps → chat_app → Battery usage → Allow background activity** (and **Auto-launch**) so killed-state calls and messages arrive instantaneously.

---

<p align="center">
  Built with Flutter, Firebase & WebRTC ✨
</p>
