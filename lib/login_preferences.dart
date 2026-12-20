import 'package:shared_preferences/shared_preferences.dart';

/// Stores login choices only. Firebase manages the authenticated session.
class LoginPreferences {
  static const rememberKey = 'remember_conductor';
  static const emailKey = 'remembered_conductor_email';
  final bool remember;
  final String email;
  const LoginPreferences({required this.remember, required this.email});

  static Future<LoginPreferences> load() async {
    final preferences = await SharedPreferences.getInstance();
    final remember = preferences.getBool(rememberKey) ?? false;
    return LoginPreferences(
      remember: remember,
      email: remember ? preferences.getString(emailKey) ?? '' : '',
    );
  }

  Future<void> save() async {
    final preferences = await SharedPreferences.getInstance();
    final saved = await preferences.setBool(rememberKey, remember);
    final emailSaved = remember
        ? await preferences.setString(emailKey, email.trim())
        : await preferences.remove(emailKey);
    if (!saved || !emailSaved) {
      throw StateError(
        'Unable to save your login preference. Please try again.',
      );
    }
  }

  static Future<void> applySessionChoice(
    Future<void> Function() signOut,
  ) async {
    final choice = await load();
    if (!choice.remember) await signOut();
  }
}
