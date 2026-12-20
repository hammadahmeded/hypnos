import 'dart:convert';
import 'dart:io';

class UpdateCheckResult {
  final bool hasUpdate;
  final String currentVersion;
  final String latestVersion;
  final String releaseNotes;
  final String releasePageUrl;
  final String? arm64ApkUrl;
  final String? universalApkUrl;

  const UpdateCheckResult({
    required this.hasUpdate,
    required this.currentVersion,
    required this.latestVersion,
    required this.releaseNotes,
    required this.releasePageUrl,
    this.arm64ApkUrl,
    this.universalApkUrl,
  });
}

class UpdateCheckService {
  static const currentVersion = '1.0.0.2';
  static const _latestReleaseApi =
      'https://api.github.com/repos/hammadahmeded/hypnos/releases/latest';

  /// Opt-in manual check against GitHub Releases. Only connects when invoked.
  static Future<UpdateCheckResult> checkForUpdates() async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 10);
    try {
      final req = await client.getUrl(Uri.parse(_latestReleaseApi));
      req.headers.set('Accept', 'application/vnd.github+json');
      req.headers.set('User-Agent', 'Hypnos-Android/$currentVersion');
      final res = await req.close();

      if (res.statusCode != 200) {
        throw HttpException('GitHub returned HTTP ${res.statusCode}');
      }

      final body = await res.transform(utf8.decoder).join();
      final json = jsonDecode(body) as Map<String, dynamic>;

      final rawTag = (json['tag_name'] as String? ?? '').trim();
      final latestVersion = rawTag.replaceFirst(RegExp(r'^[vV]'), '');
      final notes = (json['body'] as String? ?? '').trim();
      final htmlUrl = json['html_url'] as String? ??
          'https://github.com/hammadahmeded/hypnos/releases/latest';

      String? arm64Url;
      String? universalUrl;
      final assets = json['assets'] as List<dynamic>? ?? [];
      for (final a in assets) {
        if (a is! Map<String, dynamic>) continue;
        final name = (a['name'] as String? ?? '').toLowerCase();
        final url = a['browser_download_url'] as String?;
        if (url == null) continue;
        if (name.contains('arm64')) {
          arm64Url = url;
        } else if (name.endsWith('.apk')) {
          universalUrl = url;
        }
      }

      return UpdateCheckResult(
        hasUpdate: isNewerVersion(latestVersion, currentVersion),
        currentVersion: currentVersion,
        latestVersion: latestVersion.isEmpty ? currentVersion : latestVersion,
        releaseNotes: notes,
        releasePageUrl: htmlUrl,
        arm64ApkUrl: arm64Url,
        universalApkUrl: universalUrl,
      );
    } finally {
      client.close(force: true);
    }
  }

  static bool isNewerVersion(String latest, String current) {
    final lParts = latest
        .split('.')
        .map((p) => int.tryParse(p.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0)
        .toList();
    final cParts = current
        .split('.')
        .map((p) => int.tryParse(p.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0)
        .toList();
    final len = lParts.length > cParts.length ? lParts.length : cParts.length;
    for (int i = 0; i < len; i++) {
      final l = i < lParts.length ? lParts[i] : 0;
      final c = i < cParts.length ? cParts[i] : 0;
      if (l > c) return true;
      if (l < c) return false;
    }
    return false;
  }
}
