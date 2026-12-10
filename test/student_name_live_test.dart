import 'dart:typed_data';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    hide GlobalCupertinoLocalizations, GlobalMaterialLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:neonote/l10n/app_localizations.dart';
import 'package:neonote/main.dart' show themeBox;
import 'package:neonote/momotalk/mohome.dart';
import 'package:neonote/store/note_store.dart';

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

  testWidgets('student name settings update chat detail live', (tester) async {
    await Hive.box(themeBox).put('mochar_nameLanguage', 'ja');
    await Hive.box(themeBox).put('mochar_showSurname', true);
    await Hive.box(themeBox).put('mochar_reverseName', false);
    await tester.pumpWidget(
      _wrap(
        MoChatDetailPage(
          chatId: 'c1',
          title: '小鸟游星野',
          avatarUrl: '',
          studentId: 76,
          familyName: '小鸟游',
          givenName: '星野',
          familyNames: const {'ja': '小鳥遊'},
          givenNames: const {'ja': 'ホシノ'},
          fullNames: const {'ja': '小鳥遊ホシノ'},
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('小鳥遊ホシノ'), findsWidgets);

    await Hive.box(themeBox).put('mochar_showSurname', false);
    NoteStore.revision.value++;
    await tester.pumpAndSettle();
    expect(find.text('ホシノ'), findsWidgets);
    expect(find.text('小鳥遊ホシノ'), findsNothing);
  });
}
