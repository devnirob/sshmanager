import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sshmanager/main.dart';
import 'package:sshmanager/data.dart';

void main() {
  const server = Server(
    'বাংলা',
    'example.org',
    'alice',
    22,
    'prod',
    'web',
    true,
    '.',
  );
  setUp(() => SharedPreferences.setMockInitialValues({}));
  test(
    'persist profiles without credentials and reject changed host keys',
    () async {
      final library = Library(await SharedPreferences.getInstance());
      await library.save([server]);
      expect(library.load().single.matches('বাংলা prod WEB'), isTrue);
      expect(await library.verify(server, 'first', () async => false), isFalse);
      expect(await library.verify(server, 'first', () async => true), isTrue);
      expect(await library.verify(server, 'first', () async => false), isTrue);
      await expectLater(
        library.verify(server, 'changed', () async => true),
        throwsException,
      );
    },
  );
  for (final width in [360.0, 1280.0]) {
    testWidgets('Library and connection form at $width', (tester) async {
      tester.view.physicalSize = Size(width, 740);
      tester.view.devicePixelRatio = 1;
      final library = Library(await SharedPreferences.getInstance());
      await library.save([server]);
      await tester.pumpWidget(Manager(library));
      expect(find.text('SSH'), findsOneWidget);
      await tester.tap(find.text('SSH'));
      await tester.pumpAndSettle();
      expect(find.text('Connect'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add server'));
      await tester.pumpAndSettle();
      expect(find.text('Save'), findsOneWidget);
    });
  }
}
