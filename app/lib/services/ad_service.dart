import 'package:google_mobile_ads/google_mobile_ads.dart';
import '../core/app_config.dart';

/// Policy-safe AdMob manager for Android & iOS.
/// - Interstitial shows only after N completed turns + 90s cooldown, never mid-speech.
/// - Rewarded Ad grants a 30-minute ad-free session.
class AdService {
  InterstitialAd? _interstitial;
  RewardedAd? _rewarded;
  DateTime? _lastInterstitialAt;
  DateTime? _adFreeUntil;
  int _turnsSinceInterstitial = 0;

  bool get isAdFree =>
      _adFreeUntil != null && DateTime.now().isBefore(_adFreeUntil!);

  DateTime? get adFreeUntil => _adFreeUntil;

  Future<void> init() async {
    try {
      await MobileAds.instance.initialize();
      _loadInterstitial();
      _loadRewarded();
    } catch (_) {
      // Ignore AdMob init failures on emulators or devices without Play Services.
    }
  }

  BannerAd createBanner({required void Function() onLoaded}) {
    return BannerAd(
      adUnitId: AppConfig.bannerAdUnitId,
      size: AdSize.banner,
      request: const AdRequest(),
      listener: BannerAdListener(
        onAdLoaded: (_) => onLoaded(),
        onAdFailedToLoad: (ad, _) => ad.dispose(),
      ),
    )..load();
  }

  void _loadInterstitial() {
    InterstitialAd.load(
      adUnitId: AppConfig.interstitialAdUnitId,
      request: const AdRequest(),
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (ad) => _interstitial = ad,
        onAdFailedToLoad: (_) => _interstitial = null,
      ),
    );
  }

  void _loadRewarded() {
    RewardedAd.load(
      adUnitId: AppConfig.rewardedAdUnitId,
      request: const AdRequest(),
      rewardedAdLoadCallback: RewardedAdLoadCallback(
        onAdLoaded: (ad) => _rewarded = ad,
        onAdFailedToLoad: (_) => _rewarded = null,
      ),
    );
  }

  /// Call only AFTER a translation turn finishes and TTS/Mic are idle.
  void recordCompletedTurn({required bool isBusy}) {
    if (isAdFree) return;
    _turnsSinceInterstitial += 1;
    if (isBusy) return;
    if (_turnsSinceInterstitial < AppConfig.interstitialEveryTurns) return;

    final now = DateTime.now();
    if (_lastInterstitialAt != null &&
        now.difference(_lastInterstitialAt!) < AppConfig.interstitialCooldown) {
      return;
    }

    final ad = _interstitial;
    if (ad == null) {
      _loadInterstitial();
      return;
    }

    _interstitial = null;
    _turnsSinceInterstitial = 0;
    _lastInterstitialAt = now;
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (a) {
        a.dispose();
        _loadInterstitial();
      },
      onAdFailedToShowFullScreenContent: (a, _) {
        a.dispose();
        _loadInterstitial();
      },
    );
    ad.show();
  }

  Future<bool> showRewardedAdFree({required void Function() onGranted}) async {
    final ad = _rewarded;
    if (ad == null) {
      _loadRewarded();
      return false;
    }
    _rewarded = null;
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (a) {
        a.dispose();
        _loadRewarded();
      },
      onAdFailedToShowFullScreenContent: (a, _) {
        a.dispose();
        _loadRewarded();
      },
    );
    await ad.show(
      onUserEarnedReward: (_, __) {
        _adFreeUntil = DateTime.now().add(AppConfig.rewardedAdFreeDuration);
        onGranted();
      },
    );
    return true;
  }
}
