import 'package:shared_preferences/shared_preferences.dart';

class SessionService {
  static Future<void> saveSession(String token, int expiresIn) async {
    final prefs = await SharedPreferences.getInstance();

    final expiresAt = DateTime.now()
        .add(Duration(seconds: expiresIn))
        .millisecondsSinceEpoch;

    await prefs.setString('token', token);
    await prefs.setInt('expires_at', expiresAt);
  }

  static Future<String?> getToken() async {
    final prefs = await SharedPreferences.getInstance();

    final token = prefs.getString('token');
    final expiresAt = prefs.getInt('expires_at');

    if (token == null || expiresAt == null) {
      return null;
    }

    if (DateTime.now().millisecondsSinceEpoch >= expiresAt) {
      await clearSession();
      return null;
    }

    return token;
  }

  static Future<void> clearSession() async {
    final prefs = await SharedPreferences.getInstance();

    await prefs.remove('token');
    await prefs.remove('expires_at');
  }
}
