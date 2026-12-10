import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/services.dart' show rootBundle;
import 'package:material_ui/material_ui.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:http/http.dart' as http;
import 'package:neonote/l10n/app_localizations.dart';
import 'package:neonote/main.dart';
import 'package:neonote/momotalk/mochat.dart';
import 'package:neonote/services/platform_media.dart';
import 'package:neonote/store/note_store.dart';
import 'package:neonote/widgets/cached_student_avatar.dart';
import 'package:neonote/widgets/image_source_view.dart';
import 'package:neonote/widgets/app_toast.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

const List<String> _studentNameLanguageCodes = <String>[
  'zh',
  'ja',
  'en',
  'ko',
  'es',
  'ru',
];

const Map<String, List<String>> _studentNameFieldSuffixes =
    <String, List<String>>{
      'zh': <String>['cn', 'zh', 'zh_cn'],
      'ja': <String>['jp', 'ja', 'ja_jp'],
      'en': <String>['en'],
      'ko': <String>['ko', 'kr'],
      'es': <String>['es'],
      'ru': <String>['ru'],
    };

String _currentStudentNameLanguage() {
  try {
    if (!Hive.isBoxOpen(themeBox)) return 'zh';
    final box = Hive.box(themeBox);
    final stored = box.get('mochar_nameLanguage')?.toString().trim() ?? '';
    if (stored.isNotEmpty) return stored;
    final locale = box.get('localeCode')?.toString().trim() ?? '';
    return locale.isEmpty ? 'zh' : locale;
  } catch (_) {
    return 'zh';
  }
}

String _localizedStudentNamePart(String base, Map<String, String>? variants) {
  final language = _currentStudentNameLanguage();
  final localized = variants?[language]?.trim() ?? '';
  return localized.isNotEmpty ? localized : base.trim();
}

Map<String, String> _decodeNameMap(Object? raw) {
  Object? value = raw;
  if (raw is String && raw.trim().isNotEmpty) {
    try {
      value = jsonDecode(raw);
    } catch (_) {
      value = null;
    }
  }
  if (value is! Map) return const <String, String>{};
  return <String, String>{
    for (final entry in value.entries)
      if (entry.value?.toString().trim().isNotEmpty ?? false)
        entry.key.toString(): entry.value.toString().trim(),
  };
}

Map<String, String> _localizedNameVariants(
  Map<String, dynamic> map,
  String field,
  String fallback,
) {
  final base = fallback.trim();
  final variants = <String, String>{};
  for (final language in _studentNameLanguageCodes) {
    var value = '';
    for (final suffix in _studentNameFieldSuffixes[language] ?? const []) {
      final candidate = map['${field}_$suffix']?.toString().trim() ?? '';
      if (candidate.isNotEmpty) {
        value = candidate;
        break;
      }
    }
    if (value.isEmpty) value = base;
    if (value.isNotEmpty) variants[language] = value;
  }
  return variants;
}

class BuiltInStudent {
  final int id;
  final String name;
  final String familyName;
  final String givenName;
  final String avatarUrl;
  final Map<String, String> familyNames;
  final Map<String, String> givenNames;
  final Map<String, String> fullNames;
  final String variant;
  final Map<String, String> variantNames;

  const BuiltInStudent({
    required this.id,
    required this.name,
    required this.avatarUrl,
    this.familyName = '',
    this.givenName = '',
    this.familyNames = const <String, String>{},
    this.givenNames = const <String, String>{},
    this.fullNames = const <String, String>{},
    this.variant = '',
    this.variantNames = const <String, String>{},
  });

  String get displayName {
    final base = studentDisplayName(
      fullName: name,
      familyName: familyName,
      givenName: givenName,
      familyNames: familyNames,
      givenNames: givenNames,
      fullNames: fullNames,
    );
    final localizedVariant = _localizedStudentNamePart(variant, variantNames);
    return localizedVariant.isEmpty ? base : '$base · $localizedVariant';
  }

  Map<String, Object?> toMap() {
    return {
      'id': id,
      'name': name,
      'family_name': familyName,
      'given_name': givenName,
      'family_names': jsonEncode(familyNames),
      'given_names': jsonEncode(givenNames),
      'full_names': jsonEncode(fullNames),
      'variant': variant,
      'variant_names': jsonEncode(variantNames),
      'avatar_url': avatarUrl,
    };
  }

  factory BuiltInStudent.fromMap(Map<dynamic, dynamic> map) {
    return BuiltInStudent(
      id: (map['id'] as num?)?.toInt() ?? 0,
      name: map['name']?.toString() ?? '',
      familyName: map['family_name']?.toString() ?? '',
      givenName: map['given_name']?.toString() ?? '',
      familyNames: _decodeNameMap(map['family_names']),
      givenNames: _decodeNameMap(map['given_names']),
      fullNames: _decodeNameMap(map['full_names']),
      variant: map['variant']?.toString() ?? '',
      variantNames: _decodeNameMap(map['variant_names']),
      avatarUrl: map['avatar_url']?.toString() ?? '',
    );
  }
}

class CustomStudent {
  final int id;
  final String name;
  final String familyName;
  final String givenName;
  final String avatarUrl;
  final int createdAt;

  const CustomStudent({
    required this.id,
    required this.name,
    this.familyName = '',
    this.givenName = '',
    this.avatarUrl = '',
    required this.createdAt,
  });

  String get displayName => studentDisplayName(
    fullName: name,
    familyName: familyName,
    givenName: givenName,
  );

  Map<String, Object?> toMap() {
    return {
      'id': id,
      'name': name,
      'family_name': familyName,
      'given_name': givenName,
      'avatar_url': avatarUrl,
      'created_at': createdAt,
    };
  }

  factory CustomStudent.fromMap(Map<dynamic, dynamic> map) {
    final normalizedName = map['name']?.toString() ?? '';
    return CustomStudent(
      id: (map['id'] as num?)?.toInt() ?? 0,
      name: normalizedName,
      familyName: map['family_name']?.toString() ?? '',
      givenName: map['given_name']?.toString() ?? '',
      avatarUrl:
          map['avatar_url']?.toString() ?? map['avatarUrl']?.toString() ?? '',
      createdAt:
          (map['created_at'] as num?)?.toInt() ??
          (map['createdAt'] as num?)?.toInt() ??
          0,
    );
  }
}

class CustomStudentRepository {
  static const String _customTable = 'custom_students';
  static const String _builtInTable = 'built_in_students';
  static const String _hiveKey = 'custom_students';
  static const String _builtInHiveKey = 'built_in_students';
  static Database? _database;
  static bool _databaseUnavailable = false;

  static Future<Database?> _openDatabase() async {
    if (_databaseUnavailable) return null;
    if (_database != null) return _database;
    try {
      final databasePath = await getDatabasesPath();
      _database = await openDatabase(
        p.join(databasePath, 'neonote_custom_students.db'),
        version: 5,
        onCreate: (db, version) async {
          await _createTables(db);
        },
        onUpgrade: (db, oldVersion, newVersion) async {
          if (oldVersion < 2) {
            await db.execute(
              'CREATE TABLE IF NOT EXISTS $_builtInTable ('
              'id INTEGER PRIMARY KEY,'
              'name TEXT NOT NULL,'
              'avatar_url TEXT NOT NULL DEFAULT "",'
              'position INTEGER NOT NULL DEFAULT 0)',
            );
          }
          if (oldVersion < 3) {
            await _addColumnIfMissing(
              db,
              _builtInTable,
              'family_name',
              'TEXT NOT NULL DEFAULT ""',
            );
            await _addColumnIfMissing(
              db,
              _builtInTable,
              'given_name',
              'TEXT NOT NULL DEFAULT ""',
            );
            await _addColumnIfMissing(
              db,
              _customTable,
              'family_name',
              'TEXT NOT NULL DEFAULT ""',
            );
            await _addColumnIfMissing(
              db,
              _customTable,
              'given_name',
              'TEXT NOT NULL DEFAULT ""',
            );
          }
          if (oldVersion < 4) {
            await _addColumnIfMissing(
              db,
              _builtInTable,
              'family_names',
              'TEXT NOT NULL DEFAULT "{}"',
            );
            await _addColumnIfMissing(
              db,
              _builtInTable,
              'given_names',
              'TEXT NOT NULL DEFAULT "{}"',
            );
            await _addColumnIfMissing(
              db,
              _builtInTable,
              'full_names',
              'TEXT NOT NULL DEFAULT "{}"',
            );
          }
          if (oldVersion < 5) {
            await _addColumnIfMissing(
              db,
              _builtInTable,
              'variant',
              'TEXT NOT NULL DEFAULT ""',
            );
            await _addColumnIfMissing(
              db,
              _builtInTable,
              'variant_names',
              'TEXT NOT NULL DEFAULT "{}"',
            );
          }
        },
      );
      return _database;
    } catch (_) {
      _databaseUnavailable = true;
      return null;
    }
  }

  static Future<void> _createTables(Database db) async {
    await db.execute(
      'CREATE TABLE IF NOT EXISTS $_customTable ('
      'id INTEGER PRIMARY KEY,'
      'name TEXT NOT NULL,'
      'family_name TEXT NOT NULL DEFAULT "",'
      'given_name TEXT NOT NULL DEFAULT "",'
      'avatar_url TEXT NOT NULL DEFAULT "",'
      'created_at INTEGER NOT NULL)',
    );
    await db.execute(
      'CREATE TABLE IF NOT EXISTS $_builtInTable ('
      'id INTEGER PRIMARY KEY,'
      'name TEXT NOT NULL,'
      'family_name TEXT NOT NULL DEFAULT "",'
      'given_name TEXT NOT NULL DEFAULT "",'
      'family_names TEXT NOT NULL DEFAULT "{}",'
      'given_names TEXT NOT NULL DEFAULT "{}",'
      'full_names TEXT NOT NULL DEFAULT "{}",'
      'variant TEXT NOT NULL DEFAULT "",'
      'variant_names TEXT NOT NULL DEFAULT "{}",'
      'avatar_url TEXT NOT NULL DEFAULT "",'
      'position INTEGER NOT NULL DEFAULT 0)',
    );
  }

  static Future<void> _addColumnIfMissing(
    Database db,
    String table,
    String column,
    String definition,
  ) async {
    try {
      final rows = await db.rawQuery('PRAGMA table_info($table)');
      final exists = rows.any((row) => row['name']?.toString() == column);
      if (!exists) {
        await db.execute('ALTER TABLE $table ADD COLUMN $column $definition');
      }
    } catch (_) {}
  }

  static Future<List<CustomStudent>> loadAll() async {
    final database = await _openDatabase();
    if (database != null) {
      try {
        final rows = await database.query(
          _customTable,
          orderBy: 'created_at ASC',
        );
        return rows.map(CustomStudent.fromMap).toList();
      } catch (_) {}
    }
    return _loadFromHive();
  }

  static Future<void> upsert(CustomStudent student) async {
    final database = await _openDatabase();
    if (database != null) {
      try {
        await database.insert(
          _customTable,
          student.toMap(),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
        return;
      } catch (_) {}
    }
    final box = Hive.box(themeBox);
    final students = _loadFromHive();
    final index = students.indexWhere((item) => item.id == student.id);
    if (index >= 0) {
      students[index] = student;
    } else {
      students.add(student);
    }
    await box.put(_hiveKey, students.map((item) => item.toMap()).toList());
  }

  static Future<void> delete(int id) async {
    final database = await _openDatabase();
    if (database != null) {
      try {
        await database.delete(_customTable, where: 'id = ?', whereArgs: [id]);
        return;
      } catch (_) {}
    }
    final box = Hive.box(themeBox);
    final students = _loadFromHive()..removeWhere((item) => item.id == id);
    await box.put(_hiveKey, students.map((item) => item.toMap()).toList());
  }

  static Future<List<BuiltInStudent>> loadBuiltIns() async {
    final database = await _openDatabase();
    if (database != null) {
      try {
        final rows = await database.query(
          _builtInTable,
          orderBy: 'position ASC, id ASC',
        );
        if (rows.isNotEmpty) {
          return rows.map(BuiltInStudent.fromMap).toList();
        }
      } catch (_) {}
    }
    return _loadBuiltInsFromHive();
  }

  static Future<void> saveBuiltIns(List<BuiltInStudent> students) async {
    final database = await _openDatabase();
    if (database != null) {
      try {
        await database.transaction((txn) async {
          await txn.delete(_builtInTable);
          final batch = txn.batch();
          for (var index = 0; index < students.length; index++) {
            final student = students[index];
            batch.insert(_builtInTable, {
              'id': student.id,
              'name': student.name,
              'family_name': student.familyName,
              'given_name': student.givenName,
              'family_names': jsonEncode(student.familyNames),
              'given_names': jsonEncode(student.givenNames),
              'full_names': jsonEncode(student.fullNames),
              'avatar_url': student.avatarUrl,
              'position': index,
            }, conflictAlgorithm: ConflictAlgorithm.replace);
          }
          await batch.commit(noResult: true);
        });
        return;
      } catch (_) {}
    }
    await Hive.box(themeBox)
        .put(_builtInHiveKey, students.map((item) => item.toMap()).toList());
  }

  static List<CustomStudent> _loadFromHive() {
    try {
      final raw = Hive.box(themeBox).get(_hiveKey, defaultValue: <dynamic>[]);
      if (raw is List) {
        return raw.whereType<Map>().map(CustomStudent.fromMap).toList();
      }
    } catch (_) {}
    return <CustomStudent>[];
  }

  static List<BuiltInStudent> _loadBuiltInsFromHive() {
    try {
      final raw = Hive.box(themeBox)
          .get(_builtInHiveKey, defaultValue: <dynamic>[]);
      if (raw is List) {
        return raw.whereType<Map>().map(BuiltInStudent.fromMap).toList();
      }
    } catch (_) {}
    return <BuiltInStudent>[];
  }
}

class StudentPickerPage extends StatefulWidget {
  const StudentPickerPage({super.key});

  @override
  State<StudentPickerPage> createState() => _StudentPickerPageState();
}

class _StudentPickerPageState extends State<StudentPickerPage> {
  final TextEditingController _searchController = TextEditingController();
  int _tabIndex = 0;
  List<CustomStudent> _customStudents = <CustomStudent>[];
  final Map<int, String> _builtInNameCache = <int, String>{};
  final Map<int, String> _customNameCache = <int, String>{};
  String? _nameCacheLocale;
  bool _customLoading = true;
  Future<List<BuiltInStudent>>? _builtInFuture;
  static const int _builtInDataVersion = 6;
  static const int _builtInRefreshIntervalHours = 6;

  @override
  void initState() {
    super.initState();
    _builtInFuture = _loadBuiltInStudents();
    _loadCustomStudents();
    _searchController.addListener(_onSearchChanged);
    NoteStore.revision.addListener(_onNameSettingsChanged);
  }

  @override
  void dispose() {
    NoteStore.revision.removeListener(_onNameSettingsChanged);
    _searchController.removeListener(_onSearchChanged);
    _searchController.dispose();
    super.dispose();
  }

  void _onNameSettingsChanged() {
    _builtInNameCache.clear();
    _customNameCache.clear();
    if (mounted) setState(() {});
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final locale = Localizations.localeOf(context).languageCode;
    if (_nameCacheLocale != null && _nameCacheLocale != locale) {
      _builtInNameCache.clear();
      _customNameCache.clear();
    }
    _nameCacheLocale = locale;
  }

  void _onSearchChanged() {
    if (mounted) setState(() {});
  }

  String _builtInDisplayName(BuiltInStudent student) =>
      _builtInNameCache.putIfAbsent(student.id, () => student.displayName);

  String _customDisplayName(CustomStudent student) =>
      _customNameCache.putIfAbsent(student.id, () => student.displayName);

  String _normalizeSearch(String value) {
    return value.trim().toLowerCase().replaceAll(
      RegExp(r'[\s\u3000·・,，.。_\-]+'),
      '',
    );
  }

  bool _matchesSearch(String query, List<String> values) {
    final normalized = _normalizeSearch(query);
    if (normalized.isEmpty) return true;
    return values.any((value) => _normalizeSearch(value).contains(normalized));
  }

  Future<void> _loadCustomStudents() async {
    final students = await CustomStudentRepository.loadAll();
    if (!mounted) return;
    setState(() {
      _customStudents = students;
      _customLoading = false;
    });
  }

  Future<List<BuiltInStudent>> _loadBuiltInStudents({
    bool forceRefresh = false,
  }) async {
    final box = Hive.box(themeBox);
    final cached = await CustomStudentRepository.loadBuiltIns();
    final rawVersion = box.get('built_in_data_version', defaultValue: 0);
    final cachedVersion = rawVersion is int
        ? rawVersion
        : (rawVersion is num ? rawVersion.toInt() : 0);
    final lastSync = (box.get('built_in_last_sync', defaultValue: 0) as num)
        .toInt();
    final isStale =
        DateTime.now().millisecondsSinceEpoch - lastSync >
        _builtInRefreshIntervalHours * 60 * 60 * 1000;

    if (!forceRefresh &&
        cached.isNotEmpty &&
        cachedVersion >= _builtInDataVersion) {
      if (isStale) {
        unawaited(_syncBuiltInsInBackground());
      }
      return cached;
    }
    final students = await _fetchBuiltInStudents();
    await CustomStudentRepository.saveBuiltIns(students);
    await box.put('built_in_data_version', _builtInDataVersion);
    await box.put('built_in_last_sync', DateTime.now().millisecondsSinceEpoch);
    return students;
  }

  Future<void> _syncBuiltInsInBackground() async {
    try {
      final students = await _fetchBuiltInStudents();
      await CustomStudentRepository.saveBuiltIns(students);
      final box = Hive.box(themeBox);
      await box.put('built_in_data_version', _builtInDataVersion);
      await box.put(
        'built_in_last_sync',
        DateTime.now().millisecondsSinceEpoch,
      );
      if (mounted) {
        setState(
          () => _builtInFuture = Future<List<BuiltInStudent>>.value(students),
        );
      }
    } catch (_) {
      // Keep the cached roster when the game data source is unreachable.
    }
  }

  void _refreshBuiltIns() {
    setState(() {
      _builtInFuture = _loadBuiltInStudents(forceRefresh: true);
    });
  }

  Future<void> _refreshCurrentTab() async {
    if (_tabIndex == 0) {
      _refreshBuiltIns();
    } else {
      setState(() => _customLoading = true);
      await _loadCustomStudents();
    }
  }

  Future<List<BuiltInStudent>> _fetchBuiltInStudents() async {
    try {
      final students = <BuiltInStudent>[];
      final seenIds = <int>{};
      var page = 1;
      var maxPage = 1;
      do {
        final uri = Uri.parse(
          'https://api.kivo.wiki/api/v1/data/students'
          '?page=$page&page_size=1000',
        );
        final response = await http
            .get(uri)
            .timeout(const Duration(seconds: 20));
        if (response.statusCode != 200) {
          throw Exception('Kivo API returned ${response.statusCode}');
        }
        final decoded = jsonDecode(utf8.decode(response.bodyBytes));
        if (decoded is! Map) {
          throw Exception('Kivo API returned an invalid response');
        }
        final data = decoded['data'];
        if (data is! Map) {
          throw Exception('Kivo API returned no student data');
        }
        final rawStudents = data['students'];
        if (rawStudents is! List || rawStudents.isEmpty) {
          throw Exception('Kivo API returned no students');
        }
        final reportedMax = (data['max_page'] as num?)?.toInt() ?? 1;
        if (reportedMax > maxPage) maxPage = reportedMax;
        for (final item in rawStudents) {
          if (item is! Map) continue;
          final student = _studentFromKivoMap(Map<String, dynamic>.from(item));
          if (student != null && seenIds.add(student.id)) {
            students.add(student);
          }
        }
        page++;
      } while (page <= maxPage && page <= 20);

      if (students.isEmpty) {
        throw Exception('Kivo API returned no usable students');
      }
      return students;
    } catch (_) {
      // The full roster is bundled with the app, so a blocked/offline API
      // never collapses the picker to a handful of hard-coded students.
      return _loadBundledBuiltInStudents();
    }
  }

  BuiltInStudent? _studentFromKivoMap(Map<String, dynamic> map) {
    final id = (map['id'] as num?)?.toInt() ?? 0;
    final avatar = map['avatar']?.toString().trim() ?? '';
    if (id <= 0 || avatar.isEmpty) return null;
    final familyName = _firstStringValue(map, const [
      'family_name',
      'family_name_cn',
      'family_name_zh',
      'familyName',
    ]);
    final givenName = _firstStringValue(map, const [
      'given_name',
      'given_name_cn',
      'given_name_zh',
      'givenName',
    ]);
    final fullName = _firstStringValue(map, const [
      'name',
      'display_name',
      'full_name',
    ]);
    final name = fullName.isNotEmpty
        ? fullName
        : '$familyName$givenName'.trim();
    if (name.isEmpty) return null;
    final variant = _firstStringValue(map, const [
      'skin_cn',
      'skin',
      'skin_jp',
      'skin_zh_tw',
    ]);
    return BuiltInStudent(
      id: id,
      name: name,
      familyName: familyName,
      givenName: givenName,
      familyNames: _localizedNameVariants(map, 'family_name', familyName),
      givenNames: _localizedNameVariants(map, 'given_name', givenName),
      fullNames: _localizedNameVariants(map, 'name', name),
      variant: variant,
      variantNames: _localizedNameVariants(map, 'skin', variant),
      avatarUrl: _normalizeAvatar(avatar),
    );
  }

  Future<List<BuiltInStudent>> _loadBundledBuiltInStudents() async {
    try {
      final raw = await rootBundle.loadString('assets/data/students.json');
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        final students = <BuiltInStudent>[];
        for (final item in decoded) {
          if (item is! Map) continue;
          final student = BuiltInStudent.fromMap(item);
          if (student.id > 0 && student.name.trim().isNotEmpty) {
            students.add(student);
          }
        }
        if (students.isNotEmpty) return students;
      }
    } catch (_) {}
    return _fallbackBuiltInStudents;
  }

  String _firstStringValue(Map<String, dynamic> map, List<String> keys) {
    for (final key in keys) {
      final value = map[key]?.toString().trim() ?? '';
      if (value.isNotEmpty) return value;
    }
    return '';
  }

  String _normalizeAvatar(String url) {
    if (url.startsWith('//')) return 'https:$url';
    if (url.startsWith('http')) return url;
    return 'https://static.kivo.wiki$url';
  }

  Future<void> _showAddStudentDialog() async {
    final student = await showDialog<CustomStudent>(
      context: context,
      builder: (_) => const _AddCustomStudentDialog(),
    );
    if (student == null) return;
    await CustomStudentRepository.upsert(student);
    await _loadCustomStudents();
  }

  Future<void> _confirmDeleteStudent(CustomStudent student) async {
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: Text(l10n.delete),
        content: Text(student.displayName),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.confirm),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await CustomStudentRepository.delete(student.id);
    await _loadCustomStudents();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      backgroundColor: colorScheme.surface,
      appBar: AppBar(
        title: Text(
          l10n.select_student,
          style: TextStyle(
            fontFamily: 'ResourceHanCN',
            color: colorScheme.onSurface,
            fontSize: DeviceInfo.pt(20),
          ),
        ),
        centerTitle: true,
        backgroundColor: colorScheme.surface,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new, color: colorScheme.onSurface),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: Column(
        children: [
          SizedBox(height: DeviceInfo.pt(12)),
          CapsuleStyle1(
            initialIndex: _tabIndex,
            options: [l10n.built_in, l10n.custom],
            onChanged: (index) {
              setState(() => _tabIndex = index);
            },
          ),
          SizedBox(height: DeviceInfo.pt(8)),
          Expanded(
            child: IndexedStack(
              index: _tabIndex,
              children: [_buildBuiltInTab(context), _buildCustomTab(context)],
            ),
          ),
        ],
      ),
      floatingActionButton: _tabIndex == 1
          ? FloatingActionButton(
              onPressed: _showAddStudentDialog,
              backgroundColor: colorScheme.primary,
              foregroundColor: colorScheme.onPrimary,
              child: const Icon(Icons.person_add_alt_1),
            )
          : null,
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            DeviceInfo.pt(16),
            DeviceInfo.pt(6),
            DeviceInfo.pt(12),
            DeviceInfo.pt(10),
          ),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _searchController,
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    hintText: l10n.search_students,
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: _searchController.text.isEmpty
                        ? null
                        : IconButton(
                            tooltip: l10n.clear,
                            onPressed: _searchController.clear,
                            icon: const Icon(Icons.close),
                          ),
                    filled: true,
                    fillColor: colorScheme.surfaceContainerHighest.withValues(
                      alpha: 0.45,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(22),
                      borderSide: BorderSide.none,
                    ),
                    contentPadding: const EdgeInsets.symmetric(vertical: 10),
                  ),
                ),
              ),
              SizedBox(width: DeviceInfo.pt(8)),
              IconButton.filledTonal(
                tooltip: l10n.refresh,
                onPressed: _refreshCurrentTab,
                icon: const Icon(Icons.refresh_rounded),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBuiltInTab(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return FutureBuilder<List<BuiltInStudent>>(
      future: _builtInFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        final source = snapshot.data ?? _fallbackBuiltInStudents;
        final entries = <(BuiltInStudent, String)>[
          for (final student in source) (student, _builtInDisplayName(student)),
        ];
        final filtered = entries
            .where(
              (entry) => _matchesSearch(_searchController.text, [
                entry.$1.name,
                entry.$1.familyName,
                entry.$1.givenName,
                entry.$1.variant,
                ...entry.$1.variantNames.values,
                entry.$2,
              ]),
            )
            .toList();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(
                DeviceInfo.pt(20),
                DeviceInfo.pt(8),
                DeviceInfo.pt(20),
                DeviceInfo.pt(4),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.character,
                      style: TextStyle(
                        fontFamily: 'ResourceHanCN',
                        fontSize: DeviceInfo.pt(18),
                        fontWeight: FontWeight.w600,
                        color: Theme.of(context).colorScheme.onSurface,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Divider(
              height: 1,
              color: Theme.of(context).colorScheme.onSurface
                  .withValues(alpha: 0.1),
            ),
            Expanded(
              child:
                  filtered.isEmpty && _searchController.text.trim().isNotEmpty
                  ? Center(child: Text(l10n.no_student_matches))
                  : GridView.builder(
                      padding: EdgeInsets.all(DeviceInfo.pt(16)),
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: (MediaQuery.sizeOf(context).width / 92)
                            .floor()
                            .clamp(3, 6),
                        childAspectRatio: 0.82,
                        mainAxisSpacing: 12,
                        crossAxisSpacing: 12,
                      ),
                      addAutomaticKeepAlives: false,
                      itemCount: filtered.length + 1,
                      itemBuilder: (context, index) {
                        if (index == 0) {
                          return RepaintBoundary(
                            child: _AvatarCircle(
                              name: '',
                              onTap: () => Navigator.pop(context),
                            ),
                          );
                        }
                        final entry = filtered[index - 1];
                        return RepaintBoundary(
                          child: _AvatarCircle(
                            name: entry.$2,
                            imageUrl: entry.$1.avatarUrl,
                            tooltip: entry.$2,
                            onTap: () => Navigator.pop(context, entry.$1),
                          ),
                        );
                      },
                    ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildCustomTab(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    if (_customLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    final entries = <(CustomStudent, String)>[
      for (final student in _customStudents)
        (student, _customDisplayName(student)),
    ];
    final filteredStudents = entries
        .where(
          (entry) => _matchesSearch(_searchController.text, [
            entry.$1.name,
            entry.$1.familyName,
            entry.$1.givenName,
            entry.$2,
          ]),
        )
        .toList();
    if (filteredStudents.isEmpty &&
        _searchController.text.trim().isNotEmpty &&
        _customStudents.isNotEmpty) {
      return Center(child: Text(l10n.no_student_matches));
    }
    if (_customStudents.isEmpty) {
      return Center(
        child: Padding(
          padding: EdgeInsets.all(DeviceInfo.pt(32)),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.person_add_alt_1,
                size: DeviceInfo.pt(52),
                color: Theme.of(context).colorScheme.onSurface
                    .withValues(alpha: 0.4),
              ),
              SizedBox(height: DeviceInfo.pt(12)),
              Text(
                l10n.no_custom_students,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'ResourceHanCN',
                  color: Theme.of(context).colorScheme.onSurface
                      .withValues(alpha: 0.6),
                ),
              ),
            ],
          ),
        ),
      );
    }
    return GridView.builder(
      padding: EdgeInsets.fromLTRB(
        DeviceInfo.pt(16),
        DeviceInfo.pt(16),
        DeviceInfo.pt(16),
        DeviceInfo.pt(88),
      ),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: (MediaQuery.sizeOf(context).width / 92).floor().clamp(
          3,
          6,
        ),
        childAspectRatio: 0.82,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
      ),
      addAutomaticKeepAlives: false,
      itemCount: filteredStudents.length,
      itemBuilder: (context, index) {
        final entry = filteredStudents[index];
        return RepaintBoundary(
          child: _AvatarCircle(
            name: entry.$2,
            imageUrl: entry.$1.avatarUrl,
            tooltip: entry.$2,
            onTap: () => Navigator.pop(context, entry.$1),
            onLongPress: () => _confirmDeleteStudent(entry.$1),
          ),
        );
      },
    );
  }
}

class _AvatarCircle extends StatelessWidget {
  final String name;
  final String? imageUrl;
  final String? tooltip;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  const _AvatarCircle({
    required this.name,
    this.imageUrl,
    this.tooltip,
    this.onTap,
    this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colorScheme = Theme.of(context).colorScheme;
    final displayName = name.trim();
    Widget avatar = imageUrl == null || imageUrl!.isEmpty
        ? _fallbackAvatar(context)
        : CachedStudentAvatar(
            source: imageUrl!,
            fit: BoxFit.cover,
            cacheWidth: 160,
            placeholder: _fallbackAvatar(context),
            error: _fallbackAvatar(context),
          );

    if (tooltip != null && tooltip!.isNotEmpty) {
      avatar = Tooltip(message: tooltip!, child: avatar);
    }

    return Semantics(
      container: true,
      button: true,
      label: displayName.isEmpty ? l10n.cancel : '${l10n.student}：$displayName',
      onTap: onTap,
      onLongPress: onLongPress,
      child: ExcludeSemantics(
        child: Column(
          children: [
            Expanded(
              child: Material(
                color: colorScheme.onSurface.withValues(alpha: 0.06),
                shape: const CircleBorder(),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: onTap,
                  onLongPress: onLongPress,
                  customBorder: const CircleBorder(),
                  child: avatar,
                ),
              ),
            ),
            if (displayName.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  displayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'ResourceHanCN',
                    fontSize: 11,
                    color: colorScheme.onSurface,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _fallbackAvatar(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final trimmedName = name.trim();
    final firstChar = trimmedName.isEmpty ? null : trimmedName.substring(0, 1);
    if (firstChar == null) {
      return Icon(
        Icons.question_mark,
        color: colorScheme.onSurface.withValues(alpha: 0.6),
        size: 28,
      );
    }
    return Container(
      color: colorScheme.primary.withValues(alpha: 0.16),
      alignment: Alignment.center,
      child: Text(
        firstChar,
        style: TextStyle(
          fontFamily: 'ResourceHanCN',
          fontWeight: FontWeight.w600,
          color: colorScheme.primary,
          fontSize: 18,
        ),
      ),
    );
  }
}

class _AddCustomStudentDialog extends StatefulWidget {
  const _AddCustomStudentDialog();

  @override
  State<_AddCustomStudentDialog> createState() =>
      _AddCustomStudentDialogState();
}

class _AddCustomStudentDialogState extends State<_AddCustomStudentDialog> {
  late final TextEditingController _idController;
  late final TextEditingController _familyNameController;
  late final TextEditingController _givenNameController;
  String _avatarUrl = '';

  @override
  void initState() {
    super.initState();
    _idController = TextEditingController(
      text: (100000 + math.Random().nextInt(900000)).toString(),
    );
    _familyNameController = TextEditingController();
    _givenNameController = TextEditingController();
  }

  @override
  void dispose() {
    _idController.dispose();
    _familyNameController.dispose();
    _givenNameController.dispose();
    super.dispose();
  }

  void _save() {
    final id = int.tryParse(_idController.text.trim());
    final familyName = _familyNameController.text.trim();
    final givenName = _givenNameController.text.trim();
    final name = '$familyName$givenName'.trim();
    if (id == null || name.isEmpty) return;
    Navigator.pop(
      context,
      CustomStudent(
        id: id,
        name: name,
        familyName: familyName,
        givenName: givenName,
        avatarUrl: _avatarUrl.trim(),
        createdAt: DateTime.now().millisecondsSinceEpoch,
      ),
    );
  }

  Future<void> _pickAvatar() async {
    final l10n = AppLocalizations.of(context)!;
    if (!PlatformMediaService.isMobile) {
      _toast(l10n.image_pick_failed);
      return;
    }
    final path = await PlatformMediaService.pickImageFromGallery();
    if (!mounted || path == null) return;
    setState(() => _avatarUrl = path);
  }

  void _toast(String message) {
    AppToast.show(context, message, duration: const Duration(seconds: 1));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colorScheme = Theme.of(context).colorScheme;
    return Dialog(
      backgroundColor: colorScheme.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      child: SingleChildScrollView(
        padding: EdgeInsets.all(DeviceInfo.pt(24)),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n.add_custom_student,
              style: TextStyle(
                fontFamily: 'ResourceHanCN',
                fontSize: 20,
                fontWeight: FontWeight.w600,
                color: colorScheme.onSurface,
              ),
            ),
            SizedBox(height: DeviceInfo.pt(24)),
            TextField(
              controller: _idController,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: l10n.id,
                border: const UnderlineInputBorder(),
              ),
            ),
            SizedBox(height: DeviceInfo.pt(20)),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _familyNameController,
                    decoration: const InputDecoration(
                      labelText: '姓',
                      border: UnderlineInputBorder(),
                    ),
                  ),
                ),
                SizedBox(width: DeviceInfo.pt(16)),
                Expanded(
                  child: TextField(
                    controller: _givenNameController,
                    decoration: const InputDecoration(
                      labelText: '名',
                      border: UnderlineInputBorder(),
                    ),
                  ),
                ),
              ],
            ),
            SizedBox(height: DeviceInfo.pt(24)),
            Row(
              children: [
                Container(
                  width: DeviceInfo.pt(84),
                  height: DeviceInfo.pt(84),
                  decoration: BoxDecoration(
                    color: colorScheme.onSurface.withValues(alpha: 0.06),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: _avatarUrl.isEmpty
                      ? Icon(
                          Icons.person,
                          size: DeviceInfo.pt(48),
                          color: colorScheme.onSurface.withValues(alpha: 0.4),
                        )
                      : SourceImageView(
                          source: _avatarUrl,
                          fit: BoxFit.cover,
                          error: Icon(
                            Icons.broken_image_outlined,
                            color: colorScheme.onSurface.withValues(alpha: 0.4),
                          ),
                        ),
                ),
                SizedBox(width: DeviceInfo.pt(12)),
                IconButton(
                  onPressed: _pickAvatar,
                  tooltip: l10n.pick_from_gallery,
                  icon: const Icon(Icons.image_outlined),
                ),
                const Spacer(),
                TextButton(onPressed: _save, child: Text(l10n.save)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

const List<BuiltInStudent> _fallbackBuiltInStudents = <BuiltInStudent>[
  BuiltInStudent(
    id: 1,
    name: '圣园未花',
    familyName: '圣园',
    givenName: '未花',
    familyNames: <String, String>{'zh': '圣园', 'ja': '聖園'},
    givenNames: <String, String>{'zh': '未花', 'ja': 'ミカ'},
    fullNames: <String, String>{'zh': '圣园未花', 'ja': '聖園ミカ'},
    avatarUrl: 'https://static.kivo.wiki/images/students/%E5%9C%A3%E5%9B%AD%E6%9C%AA%E8%8A%B1/avatar.png',
  ),
  BuiltInStudent(
    id: 76,
    name: '小鸟游星野',
    familyName: '小鸟游',
    givenName: '星野',
    familyNames: <String, String>{'zh': '小鸟游', 'ja': '小鳥遊'},
    givenNames: <String, String>{'zh': '星野', 'ja': 'ホシノ'},
    fullNames: <String, String>{'zh': '小鸟游星野', 'ja': '小鳥遊ホシノ'},
    avatarUrl: 'https://static.kivo.wiki/images/students/%E5%B0%8F%E9%B8%9F%E6%B8%B8%20%E6%98%9F%E9%87%8E/avatar.png',
  ),
  BuiltInStudent(
    id: 86,
    name: '砂狼白子',
    familyName: '砂狼',
    givenName: '白子',
    familyNames: <String, String>{'zh': '砂狼', 'ja': '砂狼'},
    givenNames: <String, String>{'zh': '白子', 'ja': 'シロコ'},
    fullNames: <String, String>{'zh': '砂狼白子', 'ja': '砂狼シロコ'},
    avatarUrl: 'https://static.kivo.wiki/images/students/%E7%A0%82%E7%8B%BC%20%E7%99%BD%E5%AD%90/avatar.png',
  ),
  BuiltInStudent(
    id: 85,
    name: '奥空绫音',
    familyName: '奥空',
    givenName: '绫音',
    familyNames: <String, String>{'zh': '奥空', 'ja': '奥空'},
    givenNames: <String, String>{'zh': '绫音', 'ja': 'アヤネ'},
    fullNames: <String, String>{'zh': '奥空绫音', 'ja': '奥空アヤネ'},
    avatarUrl: 'https://static.kivo.wiki/images/students/%E5%A5%A5%E7%A9%BA%20%E7%BB%AB%E9%9F%B3/avatar.png',
  ),
  BuiltInStudent(
    id: 78,
    name: '十六夜野宫',
    familyName: '十六夜',
    givenName: '野宫',
    familyNames: <String, String>{'zh': '十六夜', 'ja': '十六夜'},
    givenNames: <String, String>{'zh': '野宫', 'ja': 'ノノミ'},
    fullNames: <String, String>{'zh': '十六夜野宫', 'ja': '十六夜ノノミ'},
    avatarUrl: 'https://static.kivo.wiki/images/students/%E5%8D%81%E5%85%AD%E5%A4%9C%20%E9%87%8E%E5%AE%AB/avatar.png',
  ),
  BuiltInStudent(
    id: 71,
    name: '空崎日奈',
    familyName: '空崎',
    givenName: '日奈',
    familyNames: <String, String>{'zh': '空崎', 'ja': '空崎'},
    givenNames: <String, String>{'zh': '日奈', 'ja': 'ヒナ'},
    fullNames: <String, String>{'zh': '空崎日奈', 'ja': '空崎ヒナ'},
    avatarUrl: 'https://static.kivo.wiki/images/students/%E7%A9%BA%E5%B4%8E%20%E6%97%A5%E5%A5%88/avatar.png',
  ),
];
