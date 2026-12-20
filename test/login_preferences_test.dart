import 'package:bus_eka/login_preferences.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('New login defaults to not remembered', () async {
    final choice = await LoginPreferences.load();
    expect(choice.remember, isFalse);
    expect(choice.email, isEmpty);
  });

  test('Remember stores email and choice only', () async {
    await const LoginPreferences(
      remember: true,
      email: ' bus@example.com ',
    ).save();
    final choice = await LoginPreferences.load();
    expect(choice.remember, isTrue);
    expect(choice.email, 'bus@example.com');
    final store = await SharedPreferences.getInstance();
    expect(store.getKeys(), {
      LoginPreferences.rememberKey,
      LoginPreferences.emailKey,
    });
  });

  test('Clearing Remember me removes the previous email', () async {
    await const LoginPreferences(
      remember: true,
      email: 'bus@example.com',
    ).save();
    await const LoginPreferences(
      remember: false,
      email: 'bus@example.com',
    ).save();
    expect((await LoginPreferences.load()).email, isEmpty);
    expect(
      (await SharedPreferences.getInstance()).containsKey(
        LoginPreferences.emailKey,
      ),
      isFalse,
    );
  });

  test('Restart signs out only when the login was not remembered', () async {
    var signOuts = 0;
    Future<void> signOut() async {
      signOuts++;
    }

    await LoginPreferences.applySessionChoice(signOut);
    expect(signOuts, 1);
    await const LoginPreferences(
      remember: true,
      email: 'bus@example.com',
    ).save();
    await LoginPreferences.applySessionChoice(signOut);
    expect(signOuts, 1);
    await const LoginPreferences(remember: false, email: '').save();
    await LoginPreferences.applySessionChoice(signOut);
    expect(signOuts, 2);
  });
}
