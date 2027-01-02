import 'package:sshmanager/shell.dart';
import 'package:sshmanager/data.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sshmanager/reader.dart';

void main() {
  test("production tags and hidden characters", () {
    expect(
      const Server("a", "b", "c", 22, "west, PROD", "", false, "/").production,
      isTrue,
    );
    expect(previewPaste("a\u202e\n"), "a[U+202E][U+000A]\n");
  });
  test('merge context without losing Unicode or duplicating lines', () {
    final lines = ['বাংলা', 'Foo', '文', 'foo', '🙂', 'x', 'y', 'z', 'FOO'];
    expect(excerpts(lines, 'foo', 1), ['বাংলা\nFoo\n文\nfoo\n🙂', 'z\nFOO']);
    expect(excerpts(lines, '文', 0), ['文']);
    expect(excerpts(lines, '', 0), [lines.join('\n')]);
  });
  testWidgets('filter selection on a phone', (t) async {
    t.view.physicalSize = const Size(320, 480);
    t.view.devicePixelRatio = 1;
    await t.pumpWidget(const MaterialApp(home: Reader('বাংলা\nexample\nשלום')));
    await t.enterText(find.byType(TextField), 'বাংলা');
    await t.tap(find.byTooltip('Include three surrounding lines'));
    await t.pumpAndSettle();
    expect(find.text('বাংলা'), findsWidgets);
    expect(t.widget<SelectableText>(find.byType(SelectableText)).data, 'বাংলা');
    await t.enterText(find.byType(TextField), 'absent');
    await t.pumpAndSettle();
    expect(find.text('No matching lines'), findsOneWidget);
  });
}
