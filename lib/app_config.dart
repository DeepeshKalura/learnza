// import 'model/app_enums.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../utils/logger.dart'; // Import the new logger

class AppConfig {
  late String githubToken;

  late String repoUrl;

  late PackageInfo packageInfo;

  late String sentryDnsUrl;

  late String githubOwner;
  late String githubRepo;

  Future<void> setup() async {
    log.i("Setting up AppConfig...");
    await dotenv.load(fileName: ".env");
    githubToken = dotenv.get('GITHUB_TOKEN');
    final githubBaseUrl = dotenv.get('GITHUB_BASE_URL');

    // Normalize owner/repo from GITHUB_BASE_URL: tolerate a scheme,
    // trailing slashes, or a `.git` suffix instead of assuming the raw
    // value is exactly "github.com/owner/repo" (urlParts[1] silently
    // broke on "https://github.com/owner/repo"). repoUrl carries NO
    // token - feedback_github receives it separately as gitHubToken.
    var normalized = githubBaseUrl.trim();
    normalized = normalized.replaceFirst(RegExp(r'^https?://'), '');
    normalized = normalized.replaceAll(RegExp(r'/+$'), '');
    if (normalized.endsWith('.git')) {
      normalized = normalized.substring(0, normalized.length - 4);
    }
    final urlParts = normalized
        .split('/')
        .where((part) => part.isNotEmpty)
        .toList();
    if (urlParts.length != 3 || urlParts[0] != 'github.com') {
      throw Exception(
        'Invalid GITHUB_BASE_URL format in .env file. Expected "github.com/owner/repo".',
      );
    }
    githubOwner = urlParts[1];
    githubRepo = urlParts[2];
    repoUrl = 'https://github.com/$githubOwner/$githubRepo';

    packageInfo = await PackageInfo.fromPlatform();

    sentryDnsUrl = dotenv.get('SENTRY_DNS_URL');
    log.i("AppConfig setup complete.");
  }
}
