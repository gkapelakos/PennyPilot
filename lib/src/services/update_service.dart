import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:pub_semver/pub_semver.dart';

class UpdateInfo {
  const UpdateInfo({
    required this.currentVersion,
    required this.latestVersion,
    required this.releaseUrl,
    required this.updateAvailable,
  });

  final String currentVersion;
  final String latestVersion;
  final String releaseUrl;
  final bool updateAvailable;
}

class UpdateService {
  static Future<UpdateInfo>? _cachedCheck;

  static final Uri _releasesUri = Uri.parse(
    'https://api.github.com/repos/gkapelakos/PennyPilot/releases?per_page=20',
  );

  Future<UpdateInfo> checkForUpdates() {
    return _cachedCheck ??= _fetchLatestRelease().catchError((Object error) {
      _cachedCheck = null;
      throw error;
    });
  }

  Future<UpdateInfo> _fetchLatestRelease() async {
    final packageInfo = await PackageInfo.fromPlatform();
    final current = Version.parse(packageInfo.version);

    final response = await http.get(
      _releasesUri,
      headers: const {
        'Accept': 'application/vnd.github+json',
        'X-GitHub-Api-Version': '2022-11-28',
        'User-Agent': 'PennyPilot-Android',
      },
    ).timeout(const Duration(seconds: 10));

    if (response.statusCode != 200) {
      throw Exception('Release check failed: HTTP ${response.statusCode}');
    }

    final releases = jsonDecode(response.body);
    if (releases is! List) {
      throw const FormatException('Unexpected GitHub releases response');
    }

    final candidates = <({Version version, String tag, String url})>[];
    for (final item in releases) {
      if (item is! Map<String, dynamic> || item['draft'] == true) continue;
      final tag = item['tag_name'] as String?;
      final url = item['html_url'] as String?;
      if (tag == null || url == null) continue;

      final normalizedTag = tag.startsWith('v') ? tag.substring(1) : tag;
      try {
        candidates.add((
          version: Version.parse(normalizedTag),
          tag: tag,
          url: url,
        ));
      } on FormatException {
        // Ignore release tags that do not follow semantic versioning.
      }
    }

    if (candidates.isEmpty) {
      return UpdateInfo(
        currentVersion: packageInfo.version,
        latestVersion: packageInfo.version,
        releaseUrl: 'https://github.com/gkapelakos/PennyPilot/releases',
        updateAvailable: false,
      );
    }

    candidates.sort((a, b) => b.version.compareTo(a.version));
    final latest = candidates.first;

    return UpdateInfo(
      currentVersion: packageInfo.version,
      latestVersion: latest.version.toString(),
      releaseUrl: latest.url,
      updateAvailable: latest.version > current,
    );
  }
}
