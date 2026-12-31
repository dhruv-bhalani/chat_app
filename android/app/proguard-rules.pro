# Flutter wrapper
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.** { *; }

# WebRTC
-keep class org.webrtc.** { *; }
-dontwarn org.webrtc.**

# flutter_local_notifications
-keep class com.dexterous.** { *; }

# Gson / serialization used by plugins
-keepattributes Signature
-keepattributes *Annotation*
-keep class com.google.gson.** { *; }
