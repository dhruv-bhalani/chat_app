<p align="center">
  <img src="assets/image/logo.png" width="128" alt="Chat App Logo" />
</p>

<h1 align="center">Chat App</h1>

<p align="center">
  <strong>Modern Real-Time Flutter Chat &amp; Calling App with Obsidian Gold &amp; Emerald UI, Adaptive Wallpaper-Driven Themes, WebRTC Voice/Video Calls, WhatsApp-Style Group Admin Controls &amp; FCM v1 Push Notifications.</strong>
</p>

<p align="center">
  <img src="https://img.shields.io/badge/Flutter-3.x-02569B?logo=flutter&logoColor=white" alt="Flutter" />
  <img src="https://img.shields.io/badge/Firebase-Auth%20%7C%20Firestore%20%7C%20FCM%20v1-FFCA28?logo=firebase&logoColor=black" alt="Firebase" />
  <img src="https://img.shields.io/badge/WebRTC-Voice%20%26%20Video%20Calls-10B981?logo=webrtc&logoColor=white" alt="WebRTC" />
  <img src="https://img.shields.io/badge/State-GetX-E8B85A?logoColor=black" alt="GetX" />
  <img src="https://img.shields.io/badge/Theme-Obsidian%20Gold%20%26%20Emerald-047857" alt="Theme" />
</p>

---

## 🎥 App Demo Video

> Watch the full walkthrough showcasing the Obsidian Gold &amp; Emerald redesign, adaptive wallpaper color themes, Hidden Peek Mode, group chats, call history, settings, and 1-click permissions:

- **[▶️ Watch Full Demo Video (`screenshots/app_demo.mp4`)](screenshots/app_demo.mp4)**

---

## 📸 Screenshots Showcase

### ✨ Onboarding &amp; Authentication (Split-Curved Shell + Slide-to-Auth)
| Welcome — Speed | Welcome — Groups &amp; Calls | Welcome — Wallpapers &amp; Privacy |
| :---: | :---: | :---: |
| <img src="screenshots/welcome_screen_1.png" width="230" alt="Welcome Slide 1" /> | <img src="screenshots/welcome_screen_2.png" width="230" alt="Welcome Slide 2" /> | <img src="screenshots/welcome_screen_3.png" width="230" alt="Welcome Slide 3" /> |

| Sign In (`Slide to Sign In`) | Sign Up (`Slide to Register`) | Home Feed |
| :---: | :---: | :---: |
| <img src="screenshots/login_screen.png" width="230" alt="Login Screen" /> | <img src="screenshots/register_screen.png" width="230" alt="Register Screen" /> | <img src="screenshots/home_screen.png" width="230" alt="Home Screen" /> |

### 🏠 Hidden Peek, Navigation &amp; Starred
| Hidden Peek Mode (`Seen hidden`) | Navigation Drawer | Starred Messages |
| :---: | :---: | :---: |
| <img src="screenshots/home_peek.png" width="230" alt="Hidden Peek Mode" /> | <img src="screenshots/drawer_screen.png" width="230" alt="Navigation Drawer" /> | <img src="screenshots/starred_messages_screen.png" width="230" alt="Starred Messages" /> |

### 🎨 Adaptive Wallpaper-Driven Chat Colors (1-to-1 &amp; Group)
> Changing the wallpaper — whether a **6-preset gradient** or any **custom photo from Gallery/Camera** — automatically extracts its dominant color and re-themes the **AppBar, buttons, borders, message bubbles, composer bar, send button, accents, and seen ticks**!

| 1-to-1 Chat (Emerald-Teal Auto Theme) | Smart Chat Menu | Dynamic Wallpaper Picker |
| :---: | :---: | :---: |
| <img src="screenshots/chat_screen.png" width="230" alt="1-to-1 Chat with Adaptive Theme" /> | <img src="screenshots/chat_menu.png" width="230" alt="Chat Actions Menu" /> | <img src="screenshots/wallpaper_picker.png" width="230" alt="Dynamic Wallpaper Picker" /> |

### 👥 Group Chatting, Group Info &amp; Contact Profile
| Group Chat (Warm Bronze Auto Theme) | Group Info &amp; Admin | Create New Group |
| :---: | :---: | :---: |
| <img src="screenshots/group_chat_screen.png" width="230" alt="Group Chat Adaptive Theme" /> | <img src="screenshots/group_info_screen.png" width="230" alt="Group Info" /> | <img src="screenshots/create_group_screen.png" width="230" alt="Create Group" /> |

### 📞 Profile, Call History, Settings &amp; Permissions
| Contact Info Profile | Unified Call History | Settings &amp; Appearance |
| :---: | :---: | :---: |
| <img src="screenshots/user_profile_screen.png" width="230" alt="User Profile Screen" /> | <img src="screenshots/call_history_screen.png" width="230" alt="Call History" /> | <img src="screenshots/settings_screen.png" width="230" alt="Settings Appearance" /> |

| Privacy, Cache &amp; Alerts | 1-Click All Permissions |
| :---: | :---: |
| <img src="screenshots/settings_controls.png" width="230" alt="Settings Controls" /> | <img src="screenshots/permissions_sheet.png" width="230" alt="App Permissions Sheet" /> |

---

## ✨ Key Features

### 🎨 Obsidian Gold &amp; Emerald Redesign + Adaptive Wallpapers
- Rebranded **3D Frosted Emerald &amp; Champagne Gold App Icon** (`assets/image/logo.png`) generated for Android &amp; iOS.
- Dual-mode **Material 3** theme: **Obsidian Gold &amp; Emerald (Dark)** and **Warm Ivory Gold &amp; Emerald (Light)** via `AppColors.*Of(context)`.
- **Dynamic `ChatScreenPalette`** in `lib/theme/app_theme.dart`:
  - **6 curated wallpaper presets**: *Obsidian Luxe*, *Emerald Mist*, *Champagne Dusk*, *Royal Teal*, *Velvet Noir*, and *Slate Carbon*.
  - **Custom Photo Wallpapers** (Gallery / Camera) compressed client-side and analyzed via cached 24×24 software decoding (`dart:ui` — zero extra packages) to extract a balanced seed color automatically.
  - **Per-Chat Overrides** (`dm_<roomId>`, `group_<groupId>`) + **Use Default** reset.
  - **Permanent Cloud Sync** in Firestore so wallpapers survive uninstall &amp; reinstall, accompanied by centered system messages (*"changed the chat wallpaper..."*).
- Full **responsive scaling** across small phones, standard devices, and tablets via `context.responsiveSize()` and `context.responsiveFontSize()`.

### 🔐 Onboarding &amp; Authentication
- **3-Slide Animated Welcome Onboarding** showcasing logo, calls/groups cards, and fanned wallpaper tiles.
- **Split-Curved Architectural Auth Shell** (`Sign In | Sign Up` toggle + gold `CustomPainter` arcs + overlapping 3D logo medallion).
- **iPhone-Style Slide-to-Auth Action Slider** (*"Slide to Sign In"* / *"Slide to Register"*) with emerald progress trail, gold shimmer, haptics, and elastic snap-back validation.
- Supported sign-in providers: **Email &amp; Password** (validated phone stored in Firestore), **Google Sign-In**, and **Guest (Anonymous)** login. *(Facebook &amp; GitHub login removed.)*
- **In-App Change Password** with Firebase Auth re-authentication (`updatePassword` + `passwordUpdatedAt` metadata) — **never stores plaintext passwords in Firestore** and auto-cleans legacy fields.

### 💬 1-to-1 Real-Time Messaging
- **WhatsApp-Style Inline Bubbles**: Timestamp and double-tick sit inline inside the bottom-right corner (`Hi  11:06 am ✓✓`), turning **blue (`#53BDEB`)** when seen.
- **Live Presence &amp; Typing**: Real-time `Online`, `Last seen ...`, and `typing...` indicators powered by `WidgetsBindingObserver` and room metadata streams.
- **Hidden Long-Press Peek Mode**: Long-press any 1-to-1 chat row on the Home screen to preview the **last 3 messages** while keeping **seen status completely hidden**.
- **Home Seen Status**: Outgoing latest messages display emerald double-ticks + live `Seen ... ago` gold pills ticking every 30s.
- **Rich Message Actions**: Quick emoji reactions, **Reply** (auto-scroll + highlight), **Edit**, **Copy**, **Cut**, **Forward**, **Pin/Unpin**, **Star/Unstar**, **Delete**, and **Message Info**.
- **Clickable Links &amp; Rich Preview Cards**: Automatic URL detection with cached Open Graph metadata cards (`fetchLinkPreviewMeta`) and external browser launch via `<queries>` intents.
- **Native Gallery Image Download**: Save received photos directly to **`Pictures/Chat App`** via Android `MediaStore` (`MethodChannel("com.example.chat_app/media")`) with in-dialog confirmation pill.
- **Disappearing Messages** (`Off` / `24 hours` / `7 days`), **In-Chat Search**, and **Shared Media &amp; Links Gallery**.
- **In-Chat Call Cards**: Voice, video, missed, declined, and ongoing call cards with duration (`MM:SS`) and 1-tap callback.

### 👥 Group Chatting &amp; WhatsApp-Style Admin Controls
- **Create Group** with custom photo, description, and searchable multi-select member picker.
- **WhatsApp-Style Group Permissions**:
  - `Only admins can send messages` (shows locked composer banner to non-admins)
  - `Only admins can edit group info`
  - `Allow members to add others`
  - `Allow join by invite ID`
  - `Require admin approval` with **Pending Join Requests** card (Approve / Reject)
- **Creator Protection &amp; Member Sheet**: Creator badge, View Profile, Make/Dismiss Admin, Remove Member, and Admin-only Clear Chat.
- **All-Member Read Receipts**: Double tick highlights only when **every** group member has seen the message.
- **Join Group by ID** from Home (`# Join ID`) or Navigation Drawer, plus **Group Voice &amp; Video Calls** with active join banner.

### 📞 Voice, Video Calling &amp; Call History
- **1-to-1 WebRTC P2P** &amp; **Multi-Peer Group Mesh Calling** with automatic ICE restart recovery (eliminating abrupt ~15s drops).
- **Live Voice → Video Upgrade** dialog inside active calls without disconnecting.
- **Floating Side Incoming Call Banner**: Incoming 1-to-1 and group calls slide in compactly from the right (Answer / Decline / Tap to expand full-screen).
- **Continuous Bundled Ringtone** (`call_ringtone.wav`) with native looping `MediaPlayer` + vibration and Android heads-up call notifications.
- **Unified Call History Screen** with **`All` | `Missed` | `Voice` | `Video` | `Groups`** filter chips, date headers, duration, 1-tap callback/rejoin, swipe-to-delete, and per-user Clear All (`hiddenBy`).

### 🔔 Notifications &amp; 1-Click Permissions
- **FCM HTTP v1** high-priority delivery across foreground, background, and killed states (`chat_messages` channel with default sound; `incoming_calls` channel with bundled ringtone).
- **Direct Inline Reply** from notification shade without opening the app.
- **Username-Only Alerts**: Resolves display names cleanly so emails never leak in notifications or call banners.
- **1-Click All Permissions Sheet** in Settings (`X/6` live badges for Notifications, Camera, Microphone, Photos &amp; Media, Bluetooth Audio, and Storage) with one-tap `Allow All Permissions` and `Open App Settings` fallback.

---

## 📁 Project Structure

```text
lib/
├── main.dart                                  # App startup, theme, lifecycle presence & FCM wiring
├── routes/routes.dart                         # Named GetX routes (incl. StarredMessages & CallHistory)
├── theme/app_theme.dart                       # Obsidian Gold & Emerald theme, ChatWallpaper & ChatScreenPalette
├── controllers/
│   ├── login_controller.dart
│   ├── register_controller.dart
│   ├── home_controller.dart
│   └── chat_controller.dart
├── helper/
│   ├── context_extensions.dart                # responsiveSize() & responsiveFontSize()
│   ├── link_helper.dart                       # Linkify, Open Graph preview cache & url_launcher
│   ├── media_helper.dart                      # Native MediaStore image save & fullscreen viewer
│   ├── sher_helper.dart                       # SharedPreferences (theme, toggles, per-chat wallpapers)
│   └── extension.dart
├── models/
│   ├── user_model.dart
│   ├── chat_model.dart                        # Text, image, call, system, disappearing & starred fields
│   ├── group_model.dart                       # Group permissions, admins, pending requests & seenBy
│   ├── call_model.dart
│   └── group_call_model.dart
├── services/
│   ├── api_service.dart
│   ├── euth_service.dart                      # Firebase, Google & Guest auth + password change
│   ├── firestore_service.dart                 # Users, presence, typing, chats, groups, wallpapers, starred
│   ├── call_service.dart                      # 1-to-1 WebRTC signaling & call history
│   ├── group_call_service.dart                # Multi-peer group WebRTC mesh signaling
│   ├── notification.dart                      # Batch permission checker & 1-click requester
│   └── notification_service.dart              # FCM v1, channels, Direct Reply & ringtone bridge
└── screens/
    ├── splash/splashscreen.dart
    ├── welcome/welcome.dart                   # 3-slide animated onboarding
    ├── auth/
    │   ├── widgets/auth_curved_shell.dart     # Split-curved shell + iPhone slide-to-auth slider
    │   ├── loginScreen/view/loginscreen.dart
    │   └── register_screen/view/register_screen.dart
    ├── home/view/home.dart                    # Feed, seen pills, Hidden Peek & floating call banner
    ├── chat/
    │   ├── view/chat.dart                     # 1-to-1 chat, inline ticks & adaptive wallpaper colors
    │   ├── view/starred_messages_screen.dart
    │   └── widgets/
    │       ├── chat_action_sheet.dart         # Actions, reactions, reply, pin, forward & info
    │       └── chat_extras_sheets.dart        # Wallpaper picker, disappearing timer & media gallery
    ├── group/view/
    │   ├── create_group_screen.dart
    │   ├── group_chat_screen.dart             # Group chat with adaptive wallpaper colors
    │   ├── group_info_screen.dart             # Admin controls, join requests & invite ID
    │   ├── group_call_screen.dart
    │   └── incoming_group_call_screen.dart
    ├── call/
    │   ├── call_screen.dart
    │   ├── incoming_call_screen.dart
    │   ├── call_history_screen.dart
    │   └── widgets/incoming_call_banner.dart  # Floating side incoming call banner
    ├── profile/view/user_profile_screen.dart
    └── settings/view/settings_screen.dart     # Theme, wallpaper, cache, starred & permissions sheet
```

---

## 🗄️ Firestore Collections &amp; Security Rules

| Collection | Purpose |
| :--- | :--- |
| `Users/{email_or_uid}` | `uid`, `name`, `email`, `phone`, `image`, `token`, `isOnline`, `lastSeen`, `defaultWallpaper`, `passwordUpdatedAt` |
| `Users/{id}/Starred/{itemId}` | Saved starred 1-to-1 and group messages |
| `Chatroom/{sorted_a_b}` | `typing`, `disappearAfterHours`, `wallpaper` |
| `Chatroom/{sorted_a_b}/Chats` | Text, photo, `call` &amp; `system` messages, `seenAt`, `isEdited`, `isPinned`, `isStarred`, `expiresAt`, `replyMessage`, `reaction` |
| `Groups/{groupId}` | `name`, `description`, `image`, `createdBy`, `admins`, `members`, `pendingRequests`, admin flags &amp; `wallpaper` |
| `Groups/{groupId}/Messages` | Group text, image &amp; system messages with `seenBy` array |
| `Calls/{callId}` | 1-to-1 WebRTC SDP/ICE, `status`, `videoRequest`, `answeredAt`, `endedAt`, `hiddenBy` |
| `GroupCalls/{callId}` | Group mesh calls, `participants`, `invitedMembers`, `status`, `hiddenBy` |

> Security rules are defined in [firestore.rules](firestore.rules) and [storage.rules](storage.rules) (blocking plaintext `password` fields, restricting starred items to owners, and enforcing room/group membership).

---

## ✅ Testing &amp; Verification

Run formatting, static analysis, and unit/widget tests:

```bash
flutter analyze
flutter test
```

Latest verified test suite (`15/15 passing`):
- `test/models_and_helpers_test.dart`: `UserModel` security (no plaintext password), `ChatModal`, `CallModel`, `GroupModel` admin controls &amp; pending requests, `formatDisplayName`, email validation, `ResponsiveSizeExtensions`, and `ChatScreenPalette` preset distinctness &amp; `fromSeed` contrast checks.
- `test/widget_test.dart`: `AuroraButton` &amp; `AuroraAvatar` light/dark widget tests.

---

## 🚀 Getting Started

1. **Install dependencies:**
   ```bash
   flutter pub get
   ```
2. **Firebase Configuration:**
   - Place `google-services.json` in `android/app/google-services.json`.
   - Deploy `firestore.rules` and `storage.rules` in **Firebase Console**.
   - Place your Firebase Admin SDK key at `assets/json/notification.json` *(never commit real private keys to public repos — rotate and move FCM sending to Cloud Functions for production).*
3. **Add Android SHA-1 / SHA-256** fingerprints in Firebase Console for Google Sign-In.
4. **Run the app:**
   ```bash
   flutter run
   ```
5. **Android Background Tip (OPPO / Realme / OnePlus):**
   - Enable **Settings → Apps → chat_app → Battery usage → Allow background activity** and **Auto-launch** for instant killed-state message and call alerts.

---

<p align="center">
  Built with Flutter, Firebase &amp; WebRTC ✨
</p>
