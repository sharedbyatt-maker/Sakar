import 'dart:async';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/app_config.dart';

/// Policy-safe AdMob manager for Android & iOS.
/// - Anchored Adaptive Banner for higher eCPM with clean spacing.
/// - App Open Ad capped at 4h cooldown, skipped on first launch, and never shown mid-LIVE.
/// - Interstitial shows only after N completed manual turns + 90s cooldown.
/// - Rewarded Ad is strictly opt-in and grants rewards only in `onUserEarnedReward`.
class AdService {
  static const String _kLaunchCount = 'sakar_launch_count';
  static const String _kAppOpenLastMs = 'sakar_app_open_last_ms';
  static const String _kOcrDate = 'sakar_ocr_quota_date';
  static const String _kOcrUsed = 'sakar_ocr_quota_used';
  static const String _kOcrBonus = 'sakar_ocr_quota_bonus';
  static const String _kUnderstandDate = 'sakar_understand_quota_date';
  static const String _kUnderstandUsed = 'sakar_understand_quota_used';
  static const String _kUnderstandUnlockMs = 'sakar_understand_unlock_until_ms';
  static const String _kAdFreeUntilMs = 'sakar_ad_free_until_ms';

  final Completer<void> _initCompleter = Completer<void>();
  Future<void> get ready => _initCompleter.future;

  InterstitialAd? _interstitial;
  RewardedAd? _rewarded;
  AppOpenAd? _appOpenAd;
  DateTime? _appOpenLoadedAt;
  DateTime? _lastInterstitialAt;
  DateTime? _lastFullscreenAdAt;
  DateTime? _adFreeUntil;
  bool _isShowingFullscreen = false;
  int _turnsSinceInterstitial = 0;

  bool get isAdFree =>
      _adFreeUntil != null && DateTime.now().isBefore(_adFreeUntil!);

  DateTime? get adFreeUntil => _adFreeUntil;

  Future<void> init() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final count = (prefs.getInt(_kLaunchCount) ?? 0) + 1;
      await prefs.setInt(_kLaunchCount, count);
      final savedAdFreeMs = prefs.getInt(_kAdFreeUntilMs) ?? 0;
      if (savedAdFreeMs > DateTime.now().millisecondsSinceEpoch) {
        _adFreeUntil = DateTime.fromMillisecondsSinceEpoch(savedAdFreeMs);
      }
      await MobileAds.instance.initialize();
      _loadInterstitial();
      _loadRewarded();
      _loadAppOpen();
    } catch (_) {
      // Ignore AdMob init failures on emulators or devices without Play Services.
    } finally {
      if (!_initCompleter.isCompleted) {
        _initCompleter.complete();
      }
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

  Future<BannerAd> createAdaptiveBanner({
    required int width,
    required void Function() onLoaded,
    void Function()? onFailed,
    bool useStandardSize = false,
  }) async {
    await ready.timeout(const Duration(seconds: 5), onTimeout: () {});
    AdSize size = AdSize.banner;
    if (!useStandardSize && width > 0) {
      try {
        final adaptive =
            await AdSize.getCurrentOrientationAnchoredAdaptiveBannerAdSize(
          width,
        );
        if (adaptive != null) size = adaptive;
      } catch (_) {}
    }
    return BannerAd(
      adUnitId: AppConfig.bannerAdUnitId,
      size: size,
      request: const AdRequest(),
      listener: BannerAdListener(
        onAdLoaded: (_) => onLoaded(),
        onAdFailedToLoad: (ad, _) {
          ad.dispose();
          onFailed?.call();
        },
      ),
    );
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

  void _loadAppOpen() {
    AppOpenAd.load(
      adUnitId: AppConfig.appOpenAdUnitId,
      request: const AdRequest(),
      adLoadCallback: AppOpenAdLoadCallback(
        onAdLoaded: (ad) {
          _appOpenAd = ad;
          _appOpenLoadedAt = DateTime.now();
        },
        onAdFailedToLoad: (_) {
          _appOpenAd = null;
          _appOpenLoadedAt = null;
        },
      ),
    );
  }

  /// Shows an App Open Ad on resume when allowed by policy:
  /// - Never on first install/launch
  /// - Respects 4-hour cooldown & 4-hour ad cache expiry
  /// - Never while ad-free, LIVE mode is active, or right after another fullscreen ad
  Future<void> maybeShowAppOpen({required bool isLiveActive}) async {
    if (isAdFree || isLiveActive || _isShowingFullscreen) return;

    final prefs = await SharedPreferences.getInstance();
    if ((prefs.getInt(_kLaunchCount) ?? 0) < 2) return;

    final now = DateTime.now();
    final lastShownMs = prefs.getInt(_kAppOpenLastMs) ?? 0;
    if (lastShownMs > 0 &&
        now.difference(DateTime.fromMillisecondsSinceEpoch(lastShownMs)) <
            AppConfig.appOpenCooldown) {
      return;
    }

    if (_lastFullscreenAdAt != null &&
        now.difference(_lastFullscreenAdAt!) < AppConfig.interstitialCooldown) {
      return;
    }

    final ad = _appOpenAd;
    final loadedAt = _appOpenLoadedAt;
    if (ad == null ||
        loadedAt == null ||
        now.difference(loadedAt) >= const Duration(hours: 4)) {
      ad?.dispose();
      _appOpenAd = null;
      _appOpenLoadedAt = null;
      _loadAppOpen();
      return;
    }

    _appOpenAd = null;
    _appOpenLoadedAt = null;
    _isShowingFullscreen = true;
    _lastFullscreenAdAt = now;
    await prefs.setInt(_kAppOpenLastMs, now.millisecondsSinceEpoch);

    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (a) {
        _isShowingFullscreen = false;
        a.dispose();
        _loadAppOpen();
      },
      onAdFailedToShowFullScreenContent: (a, _) {
        _isShowingFullscreen = false;
        a.dispose();
        _loadAppOpen();
      },
    );
    ad.show();
  }

  /// Call only AFTER a translation turn finishes and TTS/Mic/LIVE are idle.
  void recordCompletedTurn({required bool isBusy}) {
    if (isAdFree || _isShowingFullscreen) return;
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
    _lastFullscreenAdAt = now;
    _isShowingFullscreen = true;
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (a) {
        _isShowingFullscreen = false;
        a.dispose();
        _loadInterstitial();
      },
      onAdFailedToShowFullScreenContent: (a, _) {
        _isShowingFullscreen = false;
        a.dispose();
        _loadInterstitial();
      },
    );
    ad.show();
  }

  /// Strictly opt-in rewarded ad helper; invokes [onEarned] ONLY in `onUserEarnedReward`.
  Future<bool> showRewarded({required void Function() onEarned}) async {
    final ad = _rewarded;
    if (ad == null) {
      _loadRewarded();
      return false;
    }
    final now = DateTime.now();
    _rewarded = null;
    _isShowingFullscreen = true;
    _lastInterstitialAt = now;
    _lastFullscreenAdAt = now;

    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (a) {
        _isShowingFullscreen = false;
        a.dispose();
        _loadRewarded();
      },
      onAdFailedToShowFullScreenContent: (a, _) {
        _isShowingFullscreen = false;
        a.dispose();
        _loadRewarded();
      },
    );
    await ad.show(
      onUserEarnedReward: (_, __) {
        onEarned();
      },
    );
    return true;
  }

  Future<Duration> remainingAdFree() async {
    final now = DateTime.now();
    if (_adFreeUntil != null) {
      final diff = _adFreeUntil!.difference(now);
      if (diff > Duration.zero) return diff;
      _adFreeUntil = null;
    }
    final prefs = await SharedPreferences.getInstance();
    final savedMs = prefs.getInt(_kAdFreeUntilMs) ?? 0;
    if (savedMs <= 0) return Duration.zero;
    final until = DateTime.fromMillisecondsSinceEpoch(savedMs);
    final diff = until.difference(now);
    if (diff > Duration.zero) {
      _adFreeUntil = until;
      return diff;
    }
    await prefs.remove(_kAdFreeUntilMs);
    return Duration.zero;
  }

  Future<bool> showRewardedAdFree({required void Function() onGranted}) {
    return showRewarded(
      onEarned: () {
        final until = DateTime.now().add(AppConfig.rewardedAdFreeDuration);
        _adFreeUntil = until;
        unawaited(
          SharedPreferences.getInstance().then(
            (prefs) => prefs.setInt(_kAdFreeUntilMs, until.millisecondsSinceEpoch),
          ),
        );
        onGranted();
      },
    );
  }

  // --- Daily Quota Helpers (Cloud AI Vision OCR & AI Understand) ---

  String _todayKey() {
    final now = DateTime.now();
    final m = now.month.toString().padLeft(2, '0');
    final d = now.day.toString().padLeft(2, '0');
    return '${now.year}-$m-$d';
  }

  Future<SharedPreferences> _resetIfNewDay(
    String dateKey,
    String usedKey, {
    String? bonusKey,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final today = _todayKey();
    if (prefs.getString(dateKey) != today) {
      await prefs.setString(dateKey, today);
      await prefs.setInt(usedKey, 0);
      if (bonusKey != null) await prefs.setInt(bonusKey, 0);
    }
    return prefs;
  }

  Future<int> remainingVisionOcrScans() async {
    final prefs = await _resetIfNewDay(_kOcrDate, _kOcrUsed, bonusKey: _kOcrBonus);
    final used = prefs.getInt(_kOcrUsed) ?? 0;
    final bonus = prefs.getInt(_kOcrBonus) ?? 0;
    return (AppConfig.dailyFreeVisionOcr + bonus - used).clamp(0, 999);
  }

  Future<void> consumeVisionOcrScan() async {
    final prefs = await _resetIfNewDay(_kOcrDate, _kOcrUsed, bonusKey: _kOcrBonus);
    final used = prefs.getInt(_kOcrUsed) ?? 0;
    await prefs.setInt(_kOcrUsed, used + 1);
  }

  Future<void> grantVisionOcrBonus() async {
    final prefs = await _resetIfNewDay(_kOcrDate, _kOcrUsed, bonusKey: _kOcrBonus);
    final bonus = prefs.getInt(_kOcrBonus) ?? 0;
    await prefs.setInt(_kOcrBonus, bonus + AppConfig.rewardedOcrBonusScans);
  }

  Future<bool> isUnderstandUnlocked() async {
    final prefs = await SharedPreferences.getInstance();
    final untilMs = prefs.getInt(_kUnderstandUnlockMs) ?? 0;
    return untilMs > DateTime.now().millisecondsSinceEpoch;
  }

  Future<int> remainingUnderstandUses() async {
    final prefs = await _resetIfNewDay(_kUnderstandDate, _kUnderstandUsed);
    final used = prefs.getInt(_kUnderstandUsed) ?? 0;
    return (AppConfig.dailyFreeUnderstand - used).clamp(0, 999);
  }

  Future<bool> canUseUnderstand() async {
    if (await isUnderstandUnlocked()) return true;
    return (await remainingUnderstandUses()) > 0;
  }

  Future<void> consumeUnderstandUse() async {
    if (await isUnderstandUnlocked()) return;
    final prefs = await _resetIfNewDay(_kUnderstandDate, _kUnderstandUsed);
    final used = prefs.getInt(_kUnderstandUsed) ?? 0;
    await prefs.setInt(_kUnderstandUsed, used + 1);
  }

  Future<void> grantUnderstandUnlock() async {
    final prefs = await SharedPreferences.getInstance();
    final untilMs = DateTime.now()
        .add(AppConfig.rewardedUnderstandUnlock)
        .millisecondsSinceEpoch;
    await prefs.setInt(_kUnderstandUnlockMs, untilMs);
  }
}
