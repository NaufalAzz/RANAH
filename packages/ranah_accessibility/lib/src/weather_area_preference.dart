import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _key = 'ranah.weather.adm4';

/// ADM4 the person chose last, shared by Home, detail, and the weather entry.
Future<String?> readSelectedWeatherArea() async {
  try {
    return (await SharedPreferences.getInstance()).getString(_key);
  } on PlatformException {
    return null;
  } on MissingPluginException {
    return null;
  }
}

Future<void> saveSelectedWeatherArea(String adm4) async {
  try {
    await (await SharedPreferences.getInstance()).setString(_key, adm4);
  } on PlatformException {
    // A storage failure must not block loading the selected forecast.
  } on MissingPluginException {
    // The forecast still works without persisted preferences.
  }
}
