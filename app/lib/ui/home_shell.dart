import 'package:flutter/material.dart';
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

class _HomeShellState extends ConsumerState<HomeShell> {
  // 0: Home, 1: OCR, 2: LIVE (center), 3: Phrasebook, 4: Settings
  int _index = 2;
  BannerAd? _banner;
  bool _bannerLoaded = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      try {
        _banner = ref.read(adServiceProvider).createBanner(
          onLoaded: () {
            if (mounted) setState(() => _bannerLoaded = true);
          },
        );
      } catch (_) {}
    });
  }

  @override
  void dispose() {
    _banner?.dispose();
    super.dispose();
  }

  void _selectTab(int next) {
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

    final screens = [
      HomeDashboardScreen(
        onOpenLive: () => _selectTab(2),
        onOpenOcr: () => _selectTab(1),
        onOpenType: () => _selectTab(2),
      ),
      const OcrScreen(),
      const LiveScreen(),
      const PhrasebookScreen(),
      const SettingsScreen(),
    ];

    return Scaffold(
      body: SafeArea(
        child: IndexedStack(index: _index, children: screens),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Policy-safe AdMob banner cleanly separated above the floating dock
            if (!adFree && _bannerLoaded && _banner != null)
              Padding(
                padding: const EdgeInsets.only(top: 4, bottom: 8),
                child: SizedBox(
                  width: _banner!.size.width.toDouble(),
                  height: _banner!.size.height.toDouble(),
                  child: AdWidget(ad: _banner!),
                ),
              ),

            // Floating Rounded Pill Navigation Dock + Elevated Center LIVE Orb
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              child: SizedBox(
                height: 68,
                child: Stack(
                  clipBehavior: Clip.none,
                  alignment: Alignment.bottomCenter,
                  children: [
                    Container(
                      height: 58,
                      decoration: BoxDecoration(
                        color: SakarColors.slateSurface,
                        borderRadius: BorderRadius.circular(28),
                        border: Border.all(color: SakarColors.hairlineDark),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x55000000),
                            blurRadius: 14,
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
                          const SizedBox(width: 68),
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

                    // Elevated Circular Center LIVE Button
                    Positioned(
                      top: 0,
                      child: GestureDetector(
                        onTap: () {
                          if (_index != 2) {
                            _selectTab(2);
                          } else {
                            ref
                                .read(translatorControllerProvider.notifier)
                                .toggleLiveMode();
                          }
                        },
                        child: Container(
                          width: 58,
                          height: 58,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: liveActive
                                ? SakarColors.recordingCoral
                                : (_index == 2
                                    ? SakarColors.jadeGlow
                                    : SakarColors.sakarJade),
                            border: Border.all(
                              color: SakarColors.obsidianCanvas,
                              width: 4,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: (liveActive
                                        ? SakarColors.recordingCoral
                                        : SakarColors.jadeGlow)
                                    .withValues(alpha: 0.35),
                                blurRadius: 12,
                                offset: const Offset(0, 4),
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
                            size: 26,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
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
              color: selected ? SakarColors.jadeGlow : SakarColors.textMuted,
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                fontSize: 10,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                color: selected
                    ? SakarColors.textPrimary
                    : SakarColors.textMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
