# Chat App

A modern real-time Flutter chat application crafted with the **Midnight Aurora** dark theme, powered by **Firebase** and **WebRTC**.

## Features

- **Real-Time Messaging** — Instant one-to-one chat backed by Cloud Firestore streams.
- **Read Receipts & Seen Timer** — Single tick when delivered, electric mint **double tick** when seen, and live **`Seen X min ago`** indicator.
- **Rich Message Actions** — Long-press any message for stacked **Emoji Reactions**, **Reply** (plus swipe-to-reply), **Edit/Update**, **Delete**, **Forward** (searchable user sheet), **Copy**, **Cut**, **Pin/Unpin** (top banner with jump-to-message), and **Message Info**.
- **Voice & Video Calls** — Peer-to-peer WebRTC calling via Firestore signaling (free Google STUN servers, no extra API keys required) with incoming call screen, mute, speaker toggle, camera toggle, front/back camera switch, and live call timer.
- **Image Sharing** — Send photos from camera or gallery with automatic compression, local caching, and full-screen zoomable preview.
- **Multi-Provider Authentication** — Sign in with **Email/Password**, **Google**, **Facebook**, **GitHub**, or **Guest (Anonymous)** via Firebase Auth.
- **Push Notifications** — Real-time message and call notifications via Firebase Cloud Messaging (FCM).
- **Live User Search & Modern UI** — Midnight Aurora glassmorphic dark theme with animated splash halo, glowing onboarding cards, gradient avatar rings, and searchable user list.

## New Screenshots

<p align="center">
  <img src="screenshots/chat_screen.png" width="240" alt="Chat Screen" />
  <img src="screenshots/voice_call_screen.png" width="240" alt="Voice Call Screen" />
</p>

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

## Getting Started

1. **Install dependencies**
   ```bash
   flutter pub get
   ```
2. **Configure Firebase**
   - Add your Android SHA-1 and SHA-256 fingerprints in **Firebase Console → Project Settings**.
   - Enable **Email/Password**, **Google**, **Facebook**, **GitHub**, and **Anonymous** providers under **Authentication → Sign-in method**.
   - Download the updated `google-services.json` into `android/app/google-services.json`.
   - Ensure `assets/json/notification.json` contains your FCM service account credentials for push notifications.
3. **Run the app**
   ```bash
   flutter run
   ```
   *(Android build requires Gradle `8.14+`, AGP `8.11.1+`, Kotlin `2.2.20+`, Java `17+`, and `compileSdk 36`.)*

## Demo Video

https://github.com/user-attachments/assets/b2cad503-8114-41df-866f-4b3e7745e913

<details>
<summary>Previous Screenshots</summary>

<img src="https://github.com/user-attachments/assets/ccc9ee84-1a2b-4531-aefe-42d1f4d883b9" width="200">
<img src="https://github.com/user-attachments/assets/6f130ba2-882f-4fee-bf24-cf7f8a482410" width="200">
<img src="https://github.com/user-attachments/assets/9ab9fa56-ce31-4751-bb1b-3e8ef2ed00ed" width="200">
<img src="https://github.com/user-attachments/assets/275415d2-ec1c-4ba2-a1ab-daf6b82bdd0a" width="200">
<img src="https://github.com/user-attachments/assets/d498c4d8-6f37-4ca7-b1c4-3dbedfa6aaa6" width="200">
<img src="https://github.com/user-attachments/assets/c9f58091-7823-493a-bf15-1e5a03843766" width="200">
<img src="https://github.com/user-attachments/assets/d8aabc31-998f-4194-99c4-576e7e52b512" width="200">
<img src="https://github.com/user-attachments/assets/ff89952c-b243-4963-a9ab-6679630c422a" width="200">
<img src="https://github.com/user-attachments/assets/61767f51-23f7-47b3-a628-8666806d23a7" width="200">
<img src="https://github.com/user-attachments/assets/8a35330b-21f4-49e4-9dd3-6fe341e31f77" width="200">
<img src="https://github.com/user-attachments/assets/e682e6fe-fc13-4194-bac6-df266263b8fc" width="200">

</details>
