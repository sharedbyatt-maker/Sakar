import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import '../core/sakar_theme.dart';
import '../state/translator_controller.dart';
import 'screens/home_dashboard_screen.dart';
import 'screens/live_screen.dart';
import 'screens/ocr_screen.dart';
import 'screens/phrasebook_screen.dart';
import 'screens/settings_screen.dart';

class HomeShell extends ConsumerStatefulWidget {
  const HomeShell({super.key});

  @override
  ConsumerState<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends ConsumerState<HomeShell>
    with WidgetsBindingObserver {
  // 0: Home, 1: OCR, 2: LIVE (center), 3: Phrasebook, 4: Settings
  int _index = 2;
  BannerAd? _banner;
  bool _bannerLoaded = false;
  bool _bannerRetryScheduled = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadTopBanner());
  }

  Future<void> _loadTopBanner({bool useStandardSize = false}) async {
    if (!mounted) return;
    final width = MediaQuery.of(context).size.width.truncate();
    try {
      final banner = await ref.read(adServiceProvider).createAdaptiveBanner(
        width: width,
        useStandardSize: useStandardSize,
        onLoaded: () {
          if (mounted) setState(() => _bannerLoaded = true);
        },
        onFailed: () {
          if (!mounted) return;
          setState(() {
            _banner = null;
            _bannerLoaded = false;
          });
          if (!useStandardSize && !_bannerRetryScheduled) {
            _bannerRetryScheduled = true;
            Future.delayed(const Duration(seconds: 5), () {
              if (mounted) _loadTopBanner(useStandardSize: true);
            });
          }
        },
      );
      if (!mounted) {
        banner.dispose();
        return;
      }
      _banner?.dispose();
      _banner = banner;
      banner.load();
    } catch (_) {}
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.detached) {
      final ctrl = ref.read(translatorControllerProvider.notifier);
      ctrl.stopLiveMode();
      if (ref.read(translateApiProvider).privateMode) {
        ctrl.clearTexts();
        ctrl.clearTranscript();
      }
    }
    if (state == AppLifecycleState.resumed) {
      final liveActive = ref.read(translatorControllerProvider).liveModeActive;
      ref.read(adServiceProvider).maybeShowAppOpen(isLiveActive: liveActive);
    }
  }

  @override
  void didHaveMemoryPressure() {
    ref.read(translateApiProvider).clearMemoryCache();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _banner?.dispose();
    super.dispose();
  }

  void _selectTab(int next) {
    if (next != _index) {
      HapticFeedback.selectionClick();
    }
    if (_index == 2 && next != 2) {
      ref.read(translatorControllerProvider.notifier).stopLiveMode();
    }
    setState(() => _index = next);
  }

  @override
  Widget build(BuildContext context) {
    final adFree = ref.watch(
      translatorControllerProvider.select((s) => s.adFreeActive),
    );
    final liveActive = ref.watch(
      translatorControllerProvider.select((s) => s.liveModeActive),
    );
    final offlineOnly = ref.watch(
      translatorControllerProvider.select((s) => s.offlineModeOnly),
    );
    final privateMode = ref.watch(
      translatorControllerProvider.select((s) => s.privateMode),
    );

    final screens = [
      HomeDashboardScreen(
        onOpenLive: () => _selectTab(2),
        onOpenOcr: () => _selectTab(1),
        onOpenType: () => _selectTab(2),
        onOpenPhrasebook: () => _selectTab(3),
      ),
      OcrScreen(key: ValueKey((offlineOnly, privateMode))),
      LiveScreen(key: ValueKey('live-$privateMode')),
      const PhrasebookScreen(),
      const SettingsScreen(),
    ];

    return Scaffold(
      backgroundColor: SakarColors.obsidianCanvas,
      body: SafeArea(
        child: Column(
          children: [
            // Policy-safe AdMob Banner at the very top edge below status bar (12dp clearance)
            if (!adFree && _bannerLoaded && _banner != null)
              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(bottom: 6),
                padding: const EdgeInsets.only(top: 6, bottom: 10),
                decoration: const BoxDecoration(
                  color: SakarColors.obsidianCanvas,
                  border: Border(
                    bottom: BorderSide(
                      color: SakarColors.subtleBorder,
                      width: 0.5,
                    ),
                  ),
                ),
                alignment: Alignment.center,
                child: SizedBox(
                  width: _banner!.size.width.toDouble(),
                  height: _banner!.size.height.toDouble(),
                  child: AdWidget(ad: _banner!),
                ),
              ),
            Expanded(
              child: IndexedStack(index: _index, children: screens),
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
          child: SizedBox(
            height: 68,
            child: Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.bottomCenter,
              children: [
                // Floating Pill Dock (#0F1E24 + 0.5px edge highlight)
                Container(
                  height: 58,
                  decoration: BoxDecoration(
                    color: SakarColors.dockSurface,
                    borderRadius: BorderRadius.circular(29),
                    border: Border.all(
                      color: SakarColors.hairlineDark,
                      width: 0.75,
                    ),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x66000000),
                        blurRadius: 16,
                        offset: Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      _DockItem(
                        icon: Icons.home_outlined,
                        activeIcon: Icons.home_rounded,
                        label: 'ပင်မ',
                        selected: _index == 0,
                        onTap: () => _selectTab(0),
                      ),
                      _DockItem(
                        icon: Icons.document_scanner_outlined,
                        activeIcon: Icons.document_scanner_rounded,
                        label: 'ကင်မရာ',
                        selected: _index == 1,
                        onTap: () => _selectTab(1),
                      ),
                      const SizedBox(width: 74),
                      _DockItem(
                        icon: Icons.menu_book_outlined,
                        activeIcon: Icons.menu_book_rounded,
                        label: 'စကားစု',
                        selected: _index == 3,
                        onTap: () => _selectTab(3),
                      ),
                      _DockItem(
                        icon: Icons.tune_outlined,
                        activeIcon: Icons.tune_rounded,
                        label: 'ဆက်တင်',
                        selected: _index == 4,
                        onTap: () => _selectTab(4),
                      ),
                    ],
                  ),
                ),

                // Single Iconic Elevated Glowing Circular LIVE Button
                Positioned(
                  top: 0,
                  child: GestureDetector(
                    onTap: () {
                      HapticFeedback.mediumImpact();
                      if (_index != 2) {
                        _selectTab(2);
                      } else {
                        ref
                            .read(translatorControllerProvider.notifier)
                            .toggleLiveMode();
                      }
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      width: 60,
                      height: 60,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: liveActive
                            ? SakarColors.recordingCoral
                            : SakarColors.jadeGlow,
                        border: Border.all(
                          color: SakarColors.obsidianCanvas,
                          width: 4,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: (liveActive
                                    ? SakarColors.recordingCoral
                                    : SakarColors.jadeGlow)
                                .withValues(alpha: 0.45),
                            blurRadius: 16,
                            spreadRadius: liveActive ? 5 : 1,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: Icon(
                        liveActive
                            ? Icons.stop_rounded
                            : Icons.graphic_eq_rounded,
                        color: liveActive
                            ? Colors.white
                            : SakarColors.obsidianCanvas,
                        size: 27,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DockItem extends StatelessWidget {
  final IconData icon;
  final IconData activeIcon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _DockItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              selected ? activeIcon : icon,
              size: 21,
              color:
                  selected ? SakarColors.jadeGlow : SakarColors.textSecondary,
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                color: selected
                    ? SakarColors.jadeGlow
                    : SakarColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
