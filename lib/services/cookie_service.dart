import 'package:shared_preferences/shared_preferences.dart';

class CookieService {
  static const _key = 'youtube_cookies';

  Future<String> getCookies() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_key) ?? '';
  }

  Future<void> setCookies(String cookies) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, cookies);
  }
}
