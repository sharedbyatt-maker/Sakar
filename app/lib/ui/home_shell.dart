import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import '../state/translator_controller.dart';
import 'screens/history_screen.dart';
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
  int _index = 0;
  BannerAd? _banner;
  bool _bannerLoaded = false;

  static const _screens = [
    LiveScreen(),
    OcrScreen(),
    PhrasebookScreen(),
    HistoryScreen(),
    SettingsScreen(),
  ];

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
      } catch (_) {
        // Ignore banner load failures on emulators or devices without Play Services.
      }
    });
  }

  @override
  void dispose() {
    _banner?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final adFree = ref.watch(
      translatorControllerProvider.select((s) => s.adFreeActive),
    );

    return Scaffold(
      body: SafeArea(
        child: IndexedStack(index: _index, children: _screens),
      ),
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Policy-safe spacing separates the Banner from Mic/Nav controls.
          if (!adFree && _bannerLoaded && _banner != null)
            Padding(
              padding: const EdgeInsets.only(top: 6, bottom: 4),
              child: SizedBox(
                width: _banner!.size.width.toDouble(),
                height: _banner!.size.height.toDouble(),
                child: AdWidget(ad: _banner!),
              ),
            ),
          NavigationBar(
            selectedIndex: _index,
            onDestinationSelected: (i) {
              if (_index == 0 && i != 0) {
                ref.read(translatorControllerProvider.notifier).stopLiveMode();
              }
              setState(() => _index = i);
            },
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.translate),
                label: 'တိုက်ရိုက်',
              ),
              NavigationDestination(
                icon: Icon(Icons.document_scanner_outlined),
                label: 'ကင်မရာ',
              ),
              NavigationDestination(
                icon: Icon(Icons.menu_book_outlined),
                label: 'စကားစု',
              ),
              NavigationDestination(
                icon: Icon(Icons.history),
                label: 'မှတ်တမ်း',
              ),
              NavigationDestination(
                icon: Icon(Icons.settings_outlined),
                label: 'ဆက်တင်',
              ),
            ],
          ),
        ],
      ),
    );
  }
}
