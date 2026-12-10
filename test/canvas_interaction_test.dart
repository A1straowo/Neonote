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

  testWidgets('multi-touch pinch zooms without drawing stray strokes', (
    tester,
  ) async {
    final note = await NoteStore.addComponent(NoteComponentType.drawing);
    await tester.pumpWidget(_wrap(WorkbenchPage(component: note, isNew: true)));
    await tester.pumpAndSettle();
    final viewer = tester.widget<InteractiveViewer>(
      find.byType(InteractiveViewer),
    );
    final controller = viewer.transformationController!;
    final before = controller.value.getMaxScaleOnAxis();
    final center = tester.getCenter(find.byType(InteractiveViewer));
    final first = await tester.createGesture(pointer: 1);
    final second = await tester.createGesture(pointer: 2);
    await first.down(center - const Offset(30, 0));
    await second.down(center + const Offset(30, 0));
    await tester.pump(const Duration(milliseconds: 50));
    await first.moveTo(center - const Offset(90, 0));
    await second.moveTo(center + const Offset(90, 0));
    await tester.pump(const Duration(milliseconds: 100));
    await first.up();
    await second.up();
    await tester.pumpAndSettle();
    expect(controller.value.getMaxScaleOnAxis(), greaterThan(before));
    expect(note.strokes, isEmpty);

    await tester.dragFrom(center, const Offset(80, 30));
    await tester.pumpAndSettle();
    expect(note.strokes, isNotEmpty);
  });
}
