import 'package:shared_preferences/shared_preferences.dart';

class Session {
  static int? userID;
  static String? userName;
  static String? userEmail;
  static String? jwtToken;

  static void setUser(int id, String name, String email, {String? token}) {
    userID = id;
    userName = name;
    userEmail = email;
    jwtToken = token;
  }

  static Future<void> save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('userID', userID ?? 0);
    await prefs.setString('userName', userName ?? '');
    await prefs.setString('userEmail', userEmail ?? '');
    await prefs.setString('jwtToken', jwtToken ?? '');
  }

  static Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final id = prefs.getInt('userID');
    final name = prefs.getString('userName');
    final email = prefs.getString('userEmail');
    final token = prefs.getString('jwtToken');
    if (id != null && id != 0 && (name ?? '').isNotEmpty) {
      userID = id;
      userName = name;
      userEmail = email;
      jwtToken = token;
    }
  }

  static Future<void> clear() async {
    userID = null;
    userName = null;
    userEmail = null;
    jwtToken = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('userID');
    await prefs.remove('userName');
    await prefs.remove('userEmail');
    await prefs.remove('jwtToken');
  }

  static bool isLoggedIn() {
    return userID != null;
  }
}
