import 'dart:io';
import 'package:flutter/foundation.dart';

/// Central configuration for Backend + Cross-Platform (Android & iOS) AdMob IDs.
class AppConfig {
  // Inject via --dart-define=WORKER_BASE_URL=... --dart-define=APP_API_TOKEN=...
  static const String workerBaseUrl = String.fromEnvironment(
    'WORKER_BASE_URL',
    defaultValue: 'https://sakar-api.sharedbyatt.workers.dev',
  );
  static const String appApiToken = String.fromEnvironment(
    'APP_API_TOKEN',
    defaultValue: 'REPLACE_WITH_APP_API_TOKEN',
  );
  static const bool useTestAds = bool.fromEnvironment(
    'USE_TEST_ADS',
    defaultValue: false,
  );

  static const Duration apiTimeout = Duration(seconds: 12);
  static const int interstitialEveryTurns = 6;
  static const Duration interstitialCooldown = Duration(seconds: 90);
  static const Duration appOpenCooldown = Duration(hours: 4);
  static const Duration rewardedAdFreeDuration = Duration(minutes: 30);
  static const int dailyFreeVisionOcr = 3;
  static const int rewardedOcrBonusScans = 5;
  static const int dailyFreeUnderstand = 3;
  static const Duration rewardedUnderstandUnlock = Duration(hours: 2);

  // Google Official Test Ad Unit IDs (used in debug mode or when USE_TEST_ADS=true).
  static String get bannerAdUnitId {
    if (kDebugMode || useTestAds) {
      return Platform.isIOS
          ? 'ca-app-pub-3940256099942544/2934735716'
          : 'ca-app-pub-3940256099942544/6300978111';
    }
    return Platform.isIOS
        ? 'ca-app-pub-XXXXXXXXXXXXXXXX/IOS_BANNER_ID'
        : 'ca-app-pub-XXXXXXXXXXXXXXXX/ANDROID_BANNER_ID';
  }

  static String get interstitialAdUnitId {
    if (kDebugMode || useTestAds) {
      return Platform.isIOS
          ? 'ca-app-pub-3940256099942544/4411468910'
          : 'ca-app-pub-3940256099942544/1033173712';
    }
    return Platform.isIOS
        ? 'ca-app-pub-XXXXXXXXXXXXXXXX/IOS_INTERSTITIAL_ID'
        : 'ca-app-pub-XXXXXXXXXXXXXXXX/ANDROID_INTERSTITIAL_ID';
  }

  static String get appOpenAdUnitId {
    if (kDebugMode || useTestAds) {
      return Platform.isIOS
          ? 'ca-app-pub-3940256099942544/5575463023'
          : 'ca-app-pub-3940256099942544/9257395921';
    }
    return Platform.isIOS
        ? 'ca-app-pub-XXXXXXXXXXXXXXXX/IOS_APP_OPEN_ID'
        : 'ca-app-pub-XXXXXXXXXXXXXXXX/ANDROID_APP_OPEN_ID';
  }

  static String get rewardedAdUnitId {
    if (kDebugMode || useTestAds) {
      return Platform.isIOS
          ? 'ca-app-pub-3940256099942544/1712485313'
          : 'ca-app-pub-3940256099942544/5224354917';
    }
    return Platform.isIOS
        ? 'ca-app-pub-XXXXXXXXXXXXXXXX/IOS_REWARDED_ID'
        : 'ca-app-pub-XXXXXXXXXXXXXXXX/ANDROID_REWARDED_ID';
  }
}
