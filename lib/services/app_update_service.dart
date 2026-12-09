import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

class AppReleaseInfo {
  const AppReleaseInfo({
    required this.version,
    required this.releaseUrl,
    this.name = '',
  });

  final String version;
  final String releaseUrl;
  final String name;
}

abstract final class AppUpdateService {
  static const MethodChannel _channel = MethodChannel('neonote/app_info');
  static const String _latestReleaseApi =
      'https://api.github.com/repos/A1straowo/Neonote/releases/latest';

  static Future<String?> currentVersionName() async {
    try {
      final info = await _channel.invokeMapMethod<String, dynamic>(
        'getAppInfo',
      );
      final version = info?['versionName']?.toString().trim() ?? '';
      return version.isEmpty ? null : version;
    } catch (_) {
      return null;
    }
  }

  static Future<AppReleaseInfo?> checkLatestRelease() async {
    try {
      final response = await http
          .get(
            Uri.parse(_latestReleaseApi),
            headers: const {
              'Accept': 'application/vnd.github+json',
              'User-Agent': 'Neonote-App',
            },
          )
          .timeout(const Duration(seconds: 15));
      if (response.statusCode != 200) return null;
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is! Map) return null;
      final version = (decoded['tag_name']?.toString() ?? '')
          .replaceFirst(RegExp(r'^[vV]'), '')
          .trim();
      final url = decoded['html_url']?.toString().trim() ?? '';
      if (version.isEmpty || url.isEmpty) return null;
      return AppReleaseInfo(
        version: version,
        releaseUrl: url,
        name: decoded['name']?.toString() ?? '',
      );
    } catch (_) {
      return null;
    }
  }

  static bool isNewerVersion({
    required String latest,
    required String current,
  }) {
    final latestParts = _versionParts(latest);
    final currentParts = _versionParts(current);
    final length = latestParts.length > currentParts.length
        ? latestParts.length
        : currentParts.length;
    for (var i = 0; i < length; i++) {
      final l = i < latestParts.length ? latestParts[i] : 0;
      final c = i < currentParts.length ? currentParts[i] : 0;
      if (l > c) return true;
      if (l < c) return false;
    }
    return false;
  }

  static List<int> _versionParts(String value) {
    return value
        .split(RegExp(r'[^0-9]+'))
        .where((part) => part.isNotEmpty)
        .map((part) => int.tryParse(part) ?? 0)
        .toList(growable: false);
  }

  static Future<bool> openReleasePage(String url) async {
    try {
      return await _channel.invokeMethod<bool>('openUrl', {'url': url}) ??
          false;
    } catch (_) {
      return false;
    }
  }
}
