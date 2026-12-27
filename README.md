# Chat App

A modern real-time Flutter chat application crafted with the **Midnight Aurora** dark theme, powered by **Firebase** (Auth, Cloud Firestore, FCM) and **WebRTC** peer-to-peer calling.

## Full App Demo Video

A complete **38-second HD walkthrough** showcasing every screen of the app — from Splash & Onboarding through Login, Home, Real-Time Chat, Message Actions, and WebRTC Voice/Video Calling:

<p align="center">
  <video src="screenshots/app_demo.mp4" controls width="300"></video>
</p>

> **[Watch Full Demo Video (`screenshots/app_demo.mp4`)](screenshots/app_demo.mp4)**

---

## Features

- **Real-Time Messaging** — Instant one-to-one chat backed by Cloud Firestore live streams.
- **Read Receipts & Seen Timer** — Single tick when delivered, electric mint **double tick** when seen, and live **`Seen X min ago`** indicator.
- **Rich Message Actions** — Long-press any message for a stacked **Emoji Reaction** bar, **Reply** (plus swipe-to-reply), **Edit/Update**, **Delete**, **Forward** (searchable user sheet), **Copy**, **Cut**, **Pin/Unpin** (top banner with jump-to-message), and **Message Info**.
- **Voice & Video Calls** — Peer-to-peer WebRTC calling via Firestore signaling (free Google STUN servers, no extra API keys required) with incoming call screen, mute, speaker toggle, camera toggle, front/back camera switch, and live call timer.
- **Image Sharing** — Send photos from camera or gallery with automatic compression, temp-file caching, and full-screen zoomable preview.
- **Multi-Provider Authentication** — Sign in with **Email/Password**, **Google**, **Facebook**, **GitHub**, or **Guest (Anonymous)** via Firebase Auth.
- **Push Notifications** — Real-time message and call notifications via Firebase Cloud Messaging (FCM) and local notifications.
- **Midnight Aurora UI** — Glassmorphic dark theme with animated splash halo, glowing onboarding cards, gradient avatar rings, and live user search.

---

## App Screens & Walkthrough

### 1. Launch & Onboarding

<p align="center">
  <img src="screenshots/splash_screen.png" width="220" alt="Splash Screen" />
  <img src="screenshots/welcome_screen_1.png" width="220" alt="Welcome Slide 1" />
  <img src="screenshots/welcome_screen_2.png" width="220" alt="Welcome Slide 2" />
</p>

- **Splash Screen (`splash_screen.png`)** — Displays the app logo inside an animated pulsing Midnight Aurora gradient halo (`"Fast. Private. Expressive."`). After 3 seconds, it automatically routes logged-out users to **Welcome** and signed-in users straight to **Home**.
- **Welcome — Slide 1 (`welcome_screen_1.png`)** — Introduces the app's sleek, distraction-free real-time messaging experience with **Skip** and **Next** navigation controls.
- **Welcome — Slide 2 (`welcome_screen_2.png`)** — Highlights instant messaging and seamless photo sharing, with a gradient **Start** button that completes onboarding and opens the **Login** screen.

### 2. Authentication

<p align="center">
  <img src="screenshots/login_screen.png" width="240" alt="Login Screen" />
  <img src="screenshots/register_screen.png" width="240" alt="Register Screen" />
</p>

- **Login Screen (`login_screen.png`)** — Glassmorphic dark sign-in card with **Email** and **Password** fields (including visibility toggle), **Forgot Password**, gradient **Login** button, one-tap social sign-in buttons (**Google**, **Facebook**, **GitHub**, **Guest**), and a **Create account** link.
- **Create Account / Register Screen (`register_screen.png`)** — Sign-up form with **Username**, **Email**, **Password**, and **Confirm Password** fields, social sign-up options, and a **Login Now** link for returning users.

### 3. Home & Navigation

<p align="center">
  <img src="screenshots/home_screen.png" width="240" alt="Home Screen" />
  <img src="screenshots/drawer_screen.png" width="240" alt="Navigation Drawer" />
</p>

- **Home Screen (`home_screen.png`)** — Lists registered users from Cloud Firestore with **gradient avatar rings**, display names, emails, and a **live search bar** to instantly filter conversations. Also hosts the global incoming-call listener so users receive voice/video calls from anywhere in the app.
- **Navigation Drawer (`drawer_screen.png`)** — Features an iris-gradient **profile header** with the active user's avatar and email, quick **Messages** navigation pill, and a coral **Log out** button that safely clears Firebase and Google sessions.

### 4. Real-Time Chat & Read Receipts

<p align="center">
  <img src="screenshots/chat_screen.png" width="260" alt="Chat Screen" />
</p>

- **Chat Screen (`chat_screen.png`)** — Syncs messages in real time via Cloud Firestore with:
  - Electric mint **outgoing bubbles** and soft slate **incoming bubbles**.
  - **Single tick** (sent/delivered) and **mint double tick** (seen) plus live **`Seen X min ago`** status.
  - **Quoted replies** with swipe-to-reply support.
  - **Top bar** with user avatar, email, **Voice Call** button, and **Video Call** button.
  - **Composer bar** with message input, **Camera**, and **Gallery** buttons for compressed image sharing (cached locally for smooth scrolling).
  - **Pinned message banner** when a message is pinned in the conversation.

### 5. Rich Message Actions

<p align="center">
  <img src="screenshots/message_popup.png" width="210" alt="Emoji Reactions & Quick Actions" />
  <img src="screenshots/more_actions.png" width="210" alt="More Message Actions Grid" />
  <img src="screenshots/edit_message.png" width="210" alt="Edit Message Dialog" />
</p>
<p align="center">
  <img src="screenshots/forward_sheet.png" width="220" alt="Forward Message Sheet" />
  <img src="screenshots/message_info.png" width="220" alt="Message Info Dialog" />
</p>

- **Reactions & Quick Popup (`message_popup.png`)** — Long-pressing any message opens a clean, non-overlapping stacked **emoji reaction bar** above **Reply | Delete | More**. Reactions sync immediately to Cloud Firestore.
- **Full Actions Grid (`more_actions.png`)** — Tapping **More** opens a 4-column Midnight Aurora action sheet with **Reply**, **Edit**, **Copy**, **Cut**, **Forward**, **Pin/Unpin**, **Info**, and **Delete**.
- **Edit Message (`edit_message.png`)** — Update previously sent messages live in Firestore; updated bubbles automatically display an edited indicator.
- **Forward Message (`forward_sheet.png`)** — Searchable **Forward to...** bottom sheet to resend any text or image message to another user.
- **Message Info (`message_info.png`)** — Shows full metadata for a message: **Sender**, **Type**, **Status** (Seen/Sent), **Sent time**, **Edited state**, and **Pinned state**.

### 6. Voice & Video Calling

<p align="center">
  <img src="screenshots/voice_call_screen.png" width="250" alt="Voice Call Screen" />
</p>

- **WebRTC Voice & Video Call (`voice_call_screen.png`)** — Peer-to-peer calling powered by `flutter_webrtc` with Firestore signaling and free Google STUN servers. Displays live call status (`Ringing...` / connected timer), glowing caller avatar, and a floating control dock for **Mute Mic**, **Speaker Toggle**, **End Call** (plus **Camera Toggle** and **Switch Camera** in video calls).

---

## How the App Works

```text
Launch App
   └─► Animated Splash Screen (3s auth check)
         ├── Logged out ──► Welcome Slides (1 & 2) ──► Login / Register (Email, Google, Facebook, GitHub, Guest)
         └── Logged in  ──► Home Screen (Live Search + Drawer + Incoming Call Listener)
                              └─► Chat Screen (Firestore Real-Time Sync + Images + Seen Ticks)
                                    ├── Long-Press ──► Emoji Reactions | Reply | Edit | Copy | Cut | Forward | Pin | Info | Delete
                                    └── Top Bar    ──► WebRTC Voice Call / Video Call
```

---

## Tech Stack & Key Packages

| Package | Purpose |
| --- | --- |
| `firebase_core`, `firebase_auth`, `cloud_firestore`, `firebase_messaging` | Firebase backend, auth, real-time database & push notifications |
| `google_sign_in` | Google OAuth authentication |
| `flutter_webrtc` | Peer-to-peer voice & video calling |
| `chatview` | Chat UI, bubbles, swipe-to-reply & image viewer |
| `image_picker` | Camera & gallery image selection |
| `permission_handler` | Runtime microphone & camera permissions |
| `get` | State management & navigation |
| `flutter_local_notifications`, `googleapis_auth`, `http` | Local & FCM v1 notifications |
| `introduction_screen`, `shared_preferences` | Onboarding flow & persistence |

---

## Getting Started

1. **Install dependencies**
   ```bash
   flutter pub get
   ```
2. **Configure Firebase**
   - Add your Android **SHA-1** and **SHA-256** fingerprints in **Firebase Console → Project Settings**.
   - Enable **Email/Password**, **Google**, **Facebook**, **GitHub**, and **Anonymous** providers under **Authentication → Sign-in method**.
   - Download the updated `google-services.json` into `android/app/google-services.json`.
   - Ensure `assets/json/notification.json` contains your FCM service account credentials for push notifications.
3. **Run the app**
   ```bash
   flutter run
   ```
   *(Android build requires Gradle `8.14+`, AGP `8.11.1+`, Kotlin `2.2.20+`, Java `17+`, and `compileSdk 36`.)*
