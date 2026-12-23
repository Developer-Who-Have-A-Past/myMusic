import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

/// Set by the GitHub build. 0 means a local build, so no check is made.
const _build = int.fromEnvironment('BUILD');

const _repo = String.fromEnvironment('REPO');
const _latest = 'https://api.github.com/repos/$_repo/releases/latest';

/// Offers the newest APK from GitHub Releases, if it is newer than this one.
Future<void> checkForUpdate(BuildContext context) async {
  if (!Platform.isAndroid || _build == 0) return;
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
  try {
    final request = await client.getUrl(Uri.parse(_latest));
    final response = await request.close();
    if (response.statusCode != 200) return;
    final release = jsonDecode(await response.transform(utf8.decoder).join())
        as Map<String, dynamic>;
    final tag = release['tag_name'] as String;
    final newest = int.tryParse(tag.split('.').last) ?? 0;
    final apk = (release['assets'] as List)
        .cast<Map<String, dynamic>>()
        .where((a) => (a['name'] as String).endsWith('.apk'));
    if (newest <= _build || apk.isEmpty || !context.mounted) return;
    final url = Uri.parse(apk.first['browser_download_url'] as String);
    await showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Update available'),
        content: Text('Version $tag is ready to download.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c), child: const Text('Later')),
          FilledButton(
            onPressed: () {
              Navigator.pop(c);
              launchUrl(url, mode: LaunchMode.externalApplication);
            },
            child: const Text('Download'),
          ),
        ],
      ),
    );
  } catch (_) {
    // Offline or GitHub unreachable: keep using the app.
  } finally {
    client.close();
  }
}
