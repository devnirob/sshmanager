import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sshmanager/data.dart';
import 'package:sshmanager/passwords.dart';
import 'package:sshmanager/shell.dart';
import 'package:sshmanager/main.dart';

void main() {
  const s = Server('Demo', 'example.org', 'demo', 22, '', '', false, '.');
  test(
    'password is bound to trusted endpoint and stays out of profiles',
    () async {
      FlutterSecureStorage.setMockInitialValues({});
      SharedPreferences.setMockInitialValues({s.pinKey: 'first'});
      final lib = Library(await SharedPreferences.getInstance());
      await lib.save([s]);
      final vault = Passwords(lib);
      await vault.afterLogin(s, (
        secret: 'test-secret',
        pem: null,
        remember: true,
      ), null);
      expect(await vault.read(s), 'test-secret');
      expect(
        lib.prefs.getStringList('servers').toString(),
        isNot(contains('test-secret')),
      );
      await lib.prefs.setString(s.pinKey, 'changed');
      expect(await vault.read(s), isNull);
      await lib.prefs.setString(s.pinKey, 'first');
      await vault.forget(s);
      expect(await vault.read(s), isNull);
    },
  );
  testWidgets('password is opt-in', (t) async {
    await t.pumpWidget(const MaterialApp(home: Scaffold(body: Login(s))));
    expect(
      t.widget<CheckboxListTile>(find.byType(CheckboxListTile)).value,
      false,
    );
    await t.tap(find.text('Save password'));
    await t.pumpAndSettle();
    expect(
      t.widget<CheckboxListTile>(find.byType(CheckboxListTile)).value,
      true,
    );
  });
  testWidgets('narrow key deck supports swipe and modifiers', (t) async {
    t.view.physicalSize = const Size(320, 400);
    t.view.devicePixelRatio = 1;
    final keys = <String>[];
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ExtraKeys(control: false, alt: false, send: keys.add),
        ),
      ),
    );
    await t.tap(find.text('CTRL'));
    await t.tap(find.text('↑'));
    expect(keys, ['CTRL', '↑']);
    await t.fling(find.byType(PageView), const Offset(-290, 0), 800);
    await t.pumpAndSettle();
    await t.tap(find.text('COPY'));
    expect(keys.last, 'COPY');
  });
}
