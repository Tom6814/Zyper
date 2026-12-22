import 'package:shared_preferences/shared_preferences.dart';

const String watchModePreferenceKey = 'device_watch_mode';

Future<void> saveWatchMode(bool enabled) async {
  final preferences = await SharedPreferences.getInstance();
  await preferences.setBool(watchModePreferenceKey, enabled);
}

Future<bool> loadSavedWatchMode() async {
  try {
    final preferences = await SharedPreferences.getInstance();
    return preferences.getBool(watchModePreferenceKey) ?? false;
  } catch (_) {
    return false;
  }
}
