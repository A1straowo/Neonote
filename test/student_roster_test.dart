import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:neonote/main.dart' show themeBox;
import 'package:neonote/momotalk/student.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await Hive.openBox(themeBox, bytes: Uint8List(0));
  });

  setUp(() async {
    await Hive.box(themeBox).clear();
  });

  test('student name settings apply localization and variant labels', () async {
    await Hive.box(themeBox).put('mochar_nameLanguage', 'ja');
    const student = BuiltInStudent(
      id: 76,
      name: '小鸟游星野',
      familyName: '小鸟游',
      givenName: '星野',
      familyNames: <String, String>{'zh': '小鸟游', 'ja': '小鳥遊'},
      givenNames: <String, String>{'zh': '星野', 'ja': 'ホシノ'},
      fullNames: <String, String>{'zh': '小鸟游星野', 'ja': '小鳥遊ホシノ'},
      variant: '临战',
      variantNames: <String, String>{'zh': '临战', 'ja': '臨戦'},
      avatarUrl: '',
    );
    expect(student.displayName, '小鳥遊ホシノ · 臨戦');
    await Hive.box(themeBox).put('mochar_showSurname', false);
    expect(student.displayName, 'ホシノ · 臨戦');
    await Hive.box(themeBox).put('mochar_showSurname', true);
    await Hive.box(themeBox).put('mochar_reverseName', true);
    expect(student.displayName, 'ホシノ小鳥遊 · 臨戦');
  });

  test('bundled student roster contains the complete unique roster', () async {
    final raw = await rootBundle.loadString('assets/data/students.json');
    final list = (jsonDecode(raw) as List<dynamic>).whereType<Map>();
    final students = list.map(BuiltInStudent.fromMap).toList();
    expect(students.length, greaterThanOrEqualTo(500));
    expect(
      students.map((student) => student.id).toSet().length,
      students.length,
    );
    expect(students.any((student) => student.variant.isNotEmpty), isTrue);
    expect(
      students.any((student) => student.familyNames['ja']?.isNotEmpty ?? false),
      isTrue,
    );
  });
}
