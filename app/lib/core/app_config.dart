import 'dart:io';
import 'package:flutter/foundation.dart';

/// Central configuration for Backend + Cross-Platform (Android & iOS) AdMob IDs.
class AppConfig {
  // Inject via --dart-define=WORKER_BASE_URL=... --dart-define=APP_API_TOKEN=...
  static const String workerBaseUrl = String.fromEnvironment(
    'WORKER_BASE_URL',
    defaultValue: 'https://sakar-api.YOUR_SUBDOMAIN.workers.dev',
  );
  static const String appApiToken = String.fromEnvironment(
    'APP_API_TOKEN',
    defaultValue: 'REPLACE_WITH_APP_API_TOKEN',
  );

  static const Duration apiTimeout = Duration(seconds: 8);
  static const int interstitialEveryTurns = 7;
  static const Duration interstitialCooldown = Duration(seconds: 90);
  static const Duration rewardedAdFreeDuration = Duration(minutes: 30);

  // Google Official Test Ad Unit IDs (automatically used in debug mode).
  static String get bannerAdUnitId {
    if (kDebugMode) {
      return Platform.isIOS
          ? 'ca-app-pub-3940256099942544/2934735716'
          : 'ca-app-pub-3940256099942544/6300978111';
    }
    return Platform.isIOS
        ? 'ca-app-pub-XXXXXXXXXXXXXXXX/IOS_BANNER_ID'
        : 'ca-app-pub-XXXXXXXXXXXXXXXX/ANDROID_BANNER_ID';
  }

  static String get interstitialAdUnitId {
    if (kDebugMode) {
      return Platform.isIOS
          ? 'ca-app-pub-3940256099942544/4411468910'
          : 'ca-app-pub-3940256099942544/1033173712';
    }
    return Platform.isIOS
        ? 'ca-app-pub-XXXXXXXXXXXXXXXX/IOS_INTERSTITIAL_ID'
        : 'ca-app-pub-XXXXXXXXXXXXXXXX/ANDROID_INTERSTITIAL_ID';
  }

  static String get rewardedAdUnitId {
    if (kDebugMode) {
      return Platform.isIOS
          ? 'ca-app-pub-3940256099942544/1712485313'
          : 'ca-app-pub-3940256099942544/5224354917';
    }
    return Platform.isIOS
        ? 'ca-app-pub-XXXXXXXXXXXXXXXX/IOS_REWARDED_ID'
        : 'ca-app-pub-XXXXXXXXXXXXXXXX/ANDROID_REWARDED_ID';
  }
}
