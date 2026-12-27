import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:open_filex/open_filex.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../theme.dart';

/// Checks GitHub Releases for a newer build and offers to install it.
///
/// This is a sideloaded trial app, so there is no store to do updates for us.
/// We read the latest release from the public GitHub API, compare its tag with
/// the installed versionName, and — if it is newer — download the APK and hand
/// it to the system installer.
///
/// Deliberately NOT a silent install: that needs a system signature we do not
/// have. The user always sees Android's own install screen and confirms.
class UpdateService {
  static const _repo = 'kennyorlando65-prog/cirra';
  static const _latestUrl =
      'https://api.github.com/repos/$_repo/releases/latest';

  /// "Later" is remembered for this long so we do not nag.
  static const _snoozeKey = 'cirra.updateSnoozedUntil';
  static const Duration snoozeFor = Duration(hours: 24);

  /// Returns the newer release, or null when up to date / offline / snoozed.
  Future<UpdateInfo?> check({bool ignoreSnooze = false}) async {
    try {
      final info = await PackageInfo.fromPlatform();
      final current = _parseVersion(info.version);
      if (current == null) return null;

      if (!ignoreSnooze) {
        final prefs = await SharedPreferences.getInstance();
        final until = prefs.getString(_snoozeKey);
        if (until != null) {
          final t = DateTime.tryParse(until);
          if (t != null && DateTime.now().isBefore(t)) return null;
        }
      }

      final res = await http.get(
        Uri.parse(_latestUrl),
        headers: {
          'Accept': 'application/vnd.github+json',
          'User-Agent': 'Cirra-Android',
        },
      ).timeout(const Duration(seconds: 10));

      // No internet, rate limit, or no releases yet: fail silently.
      if (res.statusCode != 200) return null;

      final j = jsonDecode(res.body);
      if (j is! Map<String, dynamic>) return null;

      final tag = (j['tag_name'] as String?)?.trim();
      if (tag == null || tag.isEmpty) return null;

      final latest = _parseVersion(tag);
      if (latest == null) return null;

      // Same version or older: no dialog.
      if (!_isNewer(latest, current)) return null;

      // Find the APK asset.
      String? apkUrl;
      final assets = j['assets'];
      if (assets is List) {
        for (final a in assets) {
          if (a is! Map<String, dynamic>) continue;
          final name = (a['name'] as String?) ?? '';
          if (name.toLowerCase().endsWith('.apk')) {
            apkUrl = a['browser_download_url'] as String?;
            if (apkUrl != null) break;
          }
        }
      }
      if (apkUrl == null) return null;

      return UpdateInfo(
        version: tag.startsWith('v') ? tag.substring(1) : tag,
        tag: tag,
        apkUrl: apkUrl,
        notes: (j['body'] as String?) ?? '',
      );
    } catch (_) {
      // Offline, DNS failure, malformed JSON — all silent.
      return null;
    }
  }

  /// Remembers that the user chose "Later".
  Future<void> snooze() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _snoozeKey,
      DateTime.now().add(snoozeFor).toIso8601String(),
    );
  }

  /// Downloads the APK and opens the system installer.
  ///
  /// Returns null on success, or a human-readable problem.
  Future<String?> downloadAndInstall(
    UpdateInfo update, {
    void Function(double progress)? onProgress,
  }) async {
    try {
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/cirra-${update.version}.apk');
      if (await file.exists()) await file.delete();

      final client = http.Client();
      try {
        final req = http.Request('GET', Uri.parse(update.apkUrl));
        final res = await client.send(req).timeout(
              const Duration(seconds: 30),
            );
        if (res.statusCode != 200) {
          return 'Download failed (HTTP ${res.statusCode}).';
        }
        final total = res.contentLength ?? 0;
        var received = 0;
        final sink = file.openWrite();
        await for (final chunk in res.stream) {
          sink.add(chunk);
          received += chunk.length;
          if (total > 0) onProgress?.call(received / total);
        }
        await sink.flush();
        await sink.close();
      } finally {
        client.close();
      }

      // Hand it to Android. The user sees the normal install screen; if
      // "install unknown apps" is not granted yet, Android shows that prompt
      // first and we surface a clear message.
      final result = await OpenFilex.open(
        file.path,
        type: 'application/vnd.android.package-archive',
      );

      if (result.type == ResultType.done) return null;
      if (result.type == ResultType.permissionDenied) {
        return 'Allow "Install unknown apps" for Cirra, then try again.';
      }
      return result.message.isNotEmpty
          ? result.message
          : 'Could not open the installer.';
    } catch (e) {
      return 'Update failed: $e';
    }
  }

  // ---- version helpers --------------------------------------------------

  /// Exposed for tests: true when [candidate] is newer than [current].
  /// Both may carry a leading "v" and a "+build" suffix.
  @visibleForTesting
  static bool isNewerVersion(String candidate, String current) {
    final a = _parseVersion(candidate);
    final b = _parseVersion(current);
    if (a == null || b == null) return false;
    return _isNewer(a, b);
  }

  static final _digitsOnly = RegExp(r'^\d+$');

  /// "1.2.0" or "v1.2.0" -> [1, 2, 0]. Ignores any "+build" suffix.
  /// Rejects non-numeric tags (including prereleases and malformed strings).
  static List<int>? _parseVersion(String raw) {
    var s = raw.trim();
    if (s.startsWith('v') || s.startsWith('V')) s = s.substring(1);
    s = s.split('+').first;
    if (s.isEmpty) return null;
    final parts = s.split('.');
    final out = <int>[];
    for (final p in parts) {
      if (p.isEmpty || !_digitsOnly.hasMatch(p)) return null;
      final n = int.tryParse(p);
      if (n == null) return null;
      out.add(n);
    }
    return out.isEmpty ? null : out;
  }

  static bool _isNewer(List<int> a, List<int> b) {
    final len = a.length > b.length ? a.length : b.length;
    for (var i = 0; i < len; i++) {
      final x = i < a.length ? a[i] : 0;
      final y = i < b.length ? b[i] : 0;
      if (x != y) return x > y;
    }
    return false;
  }
}

class UpdateInfo {
  final String version;
  final String tag;
  final String apkUrl;
  final String notes;

  const UpdateInfo({
    required this.version,
    required this.tag,
    required this.apkUrl,
    required this.notes,
  });
}

/// Shows the "Update available" dialog. Returns true if an install was
/// attempted successfully.
Future<bool> showUpdateDialog(
  BuildContext context,
  UpdateService service,
  UpdateInfo update,
) async {
  final action = await showDialog<String>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => AlertDialog(
      backgroundColor: const Color(0xFF0E1A28),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: CirraTheme.glassBorder),
      ),
      title: Text(
        'Update available',
        style: CirraTheme.headlineStyle.copyWith(fontSize: 19),
      ),
      content: Text(
        'Cirra v${update.version} is ready. Install it now?',
        style: CirraTheme.metaStyle.copyWith(fontSize: 13.5),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop('later'),
          child: const Text(
            'Later',
            style: TextStyle(color: CirraTheme.inkFaint),
          ),
        ),
        TextButton(
          onPressed: () => Navigator.of(ctx).pop('now'),
          child: const Text(
            'Update now',
            style: TextStyle(color: CirraTheme.accent),
          ),
        ),
      ],
    ),
  );

  if (action == 'later') {
    await service.snooze();
    return false;
  }
  if (action != 'now') return false;

  // Progress dialog while the APK downloads.
  final progress = ValueNotifier<double>(0);
  if (!context.mounted) return false;

  final dialogFuture = showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => AlertDialog(
      backgroundColor: const Color(0xFF0E1A28),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: CirraTheme.glassBorder),
      ),
      content: ValueListenableBuilder<double>(
        valueListenable: progress,
        builder: (_, v, __) => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Downloading update\u2026',
              style: CirraTheme.metaStyle.copyWith(fontSize: 13.5),
            ),
            const SizedBox(height: 16),
            LinearProgressIndicator(
              value: v == 0 ? null : v,
              backgroundColor: CirraTheme.glass,
              color: CirraTheme.accent,
            ),
          ],
        ),
      ),
    ),
  );

  final problem = await service.downloadAndInstall(
    update,
    onProgress: (p) => progress.value = p,
  );

  if (context.mounted) Navigator.of(context, rootNavigator: true).pop();
  dialogFuture.whenComplete(progress.dispose);

  if (problem != null && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(problem),
        backgroundColor: const Color(0xFF1B2A47),
      ),
    );
    return false;
  }
  return true;
}
