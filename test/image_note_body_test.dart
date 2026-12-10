import 'dart:typed_data';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    hide GlobalCupertinoLocalizations, GlobalMaterialLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:neonote/l10n/app_localizations.dart';
import 'package:neonote/main.dart' show themeBox;
import 'package:neonote/store/note_store.dart';
import 'package:neonote/workbench.dart';

Widget _wrap(Widget child) => MaterialApp(
  theme: ThemeData(useMaterial3: true, splashFactory: InkRipple.splashFactory),
  locale: const Locale('zh'),
  supportedLocales: const [Locale('zh')],
  localizationsDelegates: const [
    AppLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
  ],
  home: child,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await Hive.openBox(themeBox, bytes: Uint8List(0));
  });
  setUp(() async {
    await Hive.box(themeBox).clear();
  });

  testWidgets('image note exposes editable body text alongside images', (
    tester,
  ) async {
    final note = await NoteStore.addComponent(NoteComponentType.image);
    note.title = '图片便签';
    note.text = '图片说明文字';
    note.url = '/missing/image.jpg';
    note.textBlocks = [
      NoteTextBlock(kind: NoteTextBlockKind.image, mediaPath: note.url),
    ];
    await NoteStore.saveComponent(note);
    await tester.pumpWidget(
      _wrap(WorkbenchPage(component: note, isNew: false)),
    );
    await tester.pumpAndSettle();
    final fields = tester
        .widgetList<TextField>(find.byType(TextField))
        .toList();
    expect(fields.length, greaterThanOrEqualTo(2));
    expect(fields.last.controller!.text, '图片说明文字');
    await tester.enterText(find.byType(TextField).last, '新的正文');
    await tester.pump(const Duration(milliseconds: 50));
    expect(note.text, '新的正文');
  });
}
