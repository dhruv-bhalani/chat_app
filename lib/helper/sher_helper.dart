import 'package:shared_preferences/shared_preferences.dart';

class ShrHelper {
  static const String _introKey = 'introShare';
  static const String _darkModeKey = 'settings_dark_mode';
  static const String _notificationsKey = 'settings_notifications';
  static const String _readReceiptsKey = 'settings_read_receipts';
  static const String _lastSeenKey = 'settings_last_seen';
  static const String _enterToSendKey = 'settings_enter_to_send';
  static const String _callAlertsKey = 'settings_call_alerts';
  static const String _autoDownloadKey = 'settings_auto_download';
  static const String _textSizeKey = 'settings_text_size';

  shareIntro() async {
    SharedPreferences shr = await SharedPreferences.getInstance();
    await shr.setBool(_introKey, true);
  }

  Future<bool?> introStatus() async {
    SharedPreferences share = await SharedPreferences.getInstance();
    return share.getBool(_introKey);
  }

  Future<bool> getBoolPref(String key, {bool defaultValue = true}) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(key) ?? defaultValue;
  }

  Future<void> setBoolPref(String key, bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(key, value);
  }

  Future<bool> getIsDarkMode() => getBoolPref(_darkModeKey, defaultValue: true);

  Future<void> setIsDarkMode(bool value) => setBoolPref(_darkModeKey, value);

  Future<bool> getNotificationsEnabled() =>
      getBoolPref(_notificationsKey, defaultValue: true);

  Future<void> setNotificationsEnabled(bool value) =>
      setBoolPref(_notificationsKey, value);

  Future<bool> getReadReceiptsEnabled() =>
      getBoolPref(_readReceiptsKey, defaultValue: true);

  Future<void> setReadReceiptsEnabled(bool value) =>
      setBoolPref(_readReceiptsKey, value);

  Future<bool> getLastSeenEnabled() =>
      getBoolPref(_lastSeenKey, defaultValue: true);

  Future<void> setLastSeenEnabled(bool value) =>
      setBoolPref(_lastSeenKey, value);

  Future<bool> getEnterToSendEnabled() =>
      getBoolPref(_enterToSendKey, defaultValue: false);

  Future<void> setEnterToSendEnabled(bool value) =>
      setBoolPref(_enterToSendKey, value);

  Future<bool> getCallAlertsEnabled() =>
      getBoolPref(_callAlertsKey, defaultValue: true);

  Future<void> setCallAlertsEnabled(bool value) =>
      setBoolPref(_callAlertsKey, value);

  Future<bool> getAutoDownloadEnabled() =>
      getBoolPref(_autoDownloadKey, defaultValue: true);

  Future<void> setAutoDownloadEnabled(bool value) =>
      setBoolPref(_autoDownloadKey, value);

  Future<String> getTextSize() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_textSizeKey) ?? 'Normal';
  }

  Future<void> setTextSize(String value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_textSizeKey, value);
  }

  static const String _wallpaperKey = 'settings_chat_wallpaper';
  static const String _wallpaperImageKey = 'settings_chat_wallpaper_image';

  String _wpOverrideFlag(String chatKey) =>
      'settings_chat_wallpaper_set_$chatKey';
  String _wpIdKey(String chatKey) => 'settings_chat_wallpaper_$chatKey';
  String _wpImgKey(String chatKey) => 'settings_chat_wallpaper_image_$chatKey';

  Future<bool> hasChatWallpaperOverride(String chatKey) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_wpOverrideFlag(chatKey)) ?? false;
  }

  Future<String> getChatWallpaperId({String? chatKey}) async {
    final prefs = await SharedPreferences.getInstance();
    if (chatKey != null && (prefs.getBool(_wpOverrideFlag(chatKey)) ?? false)) {
      return prefs.getString(_wpIdKey(chatKey)) ??
          prefs.getString(_wallpaperKey) ??
          'obsidian';
    }
    return prefs.getString(_wallpaperKey) ?? 'obsidian';
  }

  Future<void> setChatWallpaperId(String value, {String? chatKey}) async {
    final prefs = await SharedPreferences.getInstance();
    if (chatKey != null) {
      await prefs.setBool(_wpOverrideFlag(chatKey), true);
      await prefs.setString(_wpIdKey(chatKey), value);
    } else {
      await prefs.setString(_wallpaperKey, value);
    }
  }

  Future<String?> getChatWallpaperImage({String? chatKey}) async {
    final prefs = await SharedPreferences.getInstance();
    if (chatKey != null && (prefs.getBool(_wpOverrideFlag(chatKey)) ?? false)) {
      final chatImg = prefs.getString(_wpImgKey(chatKey));
      if (chatImg == null || chatImg.trim().isEmpty) return null;
      return chatImg;
    }
    final value = prefs.getString(_wallpaperImageKey);
    if (value == null || value.trim().isEmpty) return null;
    return value;
  }

  Future<void> setChatWallpaperImage(
    String? base64Image, {
    String? chatKey,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final targetKey = chatKey != null ? _wpImgKey(chatKey) : _wallpaperImageKey;
    if (chatKey != null) {
      await prefs.setBool(_wpOverrideFlag(chatKey), true);
    }
    if (base64Image == null || base64Image.trim().isEmpty) {
      await prefs.remove(targetKey);
    } else {
      await prefs.setString(targetKey, base64Image);
    }
  }

  Future<void> clearChatWallpaperOverride(String chatKey) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_wpOverrideFlag(chatKey));
    await prefs.remove(_wpIdKey(chatKey));
    await prefs.remove(_wpImgKey(chatKey));
  }
}
