import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/languages.dart';
import '../../core/sakar_theme.dart';
import '../../data/local_db.dart';
import '../../state/translator_controller.dart';
import 'history_screen.dart';

/// Compact Bento Home Dashboard matching the flagship dark-teal mockup:
/// single-row "Sakar" + language pill header, Bento grid with chevrons,
/// quick starter pills, and spacious Recent 2-card view.
class HomeDashboardScreen extends ConsumerWidget {
  final VoidCallback onOpenLive;
  final VoidCallback onOpenOcr;
  final VoidCallback onOpenType;
  final VoidCallback onOpenPhrasebook;

  const HomeDashboardScreen({
    super.key,
    required this.onOpenLive,
    required this.onOpenOcr,
    required this.onOpenType,
    required this.onOpenPhrasebook,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(translatorControllerProvider);
    final db = ref.read(localDbProvider);
    final ctrl = ref.read(translatorControllerProvider.notifier);

    return Container(
      decoration: SakarColors.topGlowBackground,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(
          16,
          14,
          16,
          SakarColors.dockClearance,
        ),
        children: [
          // 1. Single-Row Header: "Sakar" + "MY ⇄ TH ▾" + Circular History Icon
          Row(
            children: [
              const Text(
                'Sakar',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.3,
                  color: SakarColors.textPrimary,
                ),
              ),
              const SizedBox(width: 10),
              PopupMenuButton<AppLanguage>(
                color: SakarColors.burmeseCard,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: const BorderSide(
                    color: SakarColors.subtleBorder,
                    width: 0.5,
                  ),
                ),
                onSelected: (lang) {
                  HapticFeedback.selectionClick();
                  ctrl.setForeignLanguage(lang);
                },
                itemBuilder: (_) => AppLanguages.foreignLanguages
                    .map(
                      (lang) => PopupMenuItem<AppLanguage>(
                        value: lang,
                        child: Text(
                          '${lang.flag}  ${lang.burmeseName} (${lang.shortCode})',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: lang.apiCode == state.foreignLang.apiCode
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: lang.apiCode == state.foreignLang.apiCode
                                ? SakarColors.jadeGlow
                                : SakarColors.textPrimary,
                          ),
                        ),
                      ),
                    )
                    .toList(),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: SakarColors.foreignCard,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: SakarColors.subtleBorder,
                      width: 0.5,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'MY ⇄ ${state.foreignLang.shortCode}',
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: SakarColors.jadeGlow,
                        ),
                      ),
                      const SizedBox(width: 2),
                      const Icon(
                        Icons.arrow_drop_down_rounded,
                        size: 18,
                        color: SakarColors.jadeGlow,
                      ),
                    ],
                  ),
                ),
              ),
              const Spacer(),
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: SakarColors.foreignCard,
                  border: Border.all(
                    color: SakarColors.subtleBorder,
                    width: 0.5,
                  ),
                ),
                child: IconButton(
                  padding: EdgeInsets.zero,
                  tooltip: 'မှတ်တမ်းအားလုံး',
                  icon: const Icon(
                    Icons.history_rounded,
                    size: 20,
                    color: SakarColors.textSecondary,
                  ),
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => Scaffold(
                          appBar: AppBar(title: const Text('ဘာသာပြန် မှတ်တမ်း')),
                          body: const HistoryScreen(),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // 2. Bento Action Grid (55% Left Tonal Hero | 45% Right Stacked)
          SizedBox(
            height: 192,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Left Hero Card (~55%)
                Expanded(
                  flex: 55,
                  child: GestureDetector(
                    onTap: () {
                      HapticFeedback.mediumImpact();
                      onOpenLive();
                      if (!state.liveModeActive) {
                        ctrl.toggleLiveMode();
                      }
                    },
                    child: Container(
                      padding: const EdgeInsets.all(15),
                      decoration: BoxDecoration(
                        color: SakarColors.elevatedTeal,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: SakarColors.subtleBorder,
                          width: 0.5,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: SakarColors.jadeGlow.withValues(alpha: 0.14),
                              boxShadow: [
                                BoxShadow(
                                  color: SakarColors.jadeGlow
                                      .withValues(alpha: 0.22),
                                  blurRadius: 12,
                                ),
                              ],
                            ),
                            child: const Icon(
                              Icons.graphic_eq_rounded,
                              color: SakarColors.jadeGlow,
                              size: 22,
                            ),
                          ),
                          const Spacer(),
                          const Text(
                            'LIVE စကားပြန်',
                            style: TextStyle(
                              fontSize: 16.5,
                              fontWeight: FontWeight.w700,
                              color: SakarColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'အပြန်အလှန် တိုက်ရိုက်ပြောမည်',
                            style: TextStyle(
                              fontSize: 12,
                              color: SakarColors.textSecondary,
                              height: 1.35,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: SakarColors.jadeGlow,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: const Text(
                              'စတင်မည်',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: SakarColors.obsidianCanvas,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),

                // Right Stacked Cards (~45%)
                Expanded(
                  flex: 45,
                  child: Column(
                    children: [
                      Expanded(
                        child: _BentoSmallCard(
                          icon: Icons.document_scanner_outlined,
                          title: 'Snap & Explain',
                          subtitle: 'ကင်မရာ / ဓာတ်ပုံ',
                          onTap: onOpenOcr,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Expanded(
                        child: _BentoSmallCard(
                          icon: Icons.keyboard_outlined,
                          title: 'စာရိုက် / Paste',
                          subtitle: 'Auto-Detect',
                          onTap: onOpenType,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // 3. Quick Starter Scenario Pills
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _ScenarioPill(
                  label: '🏥 ဆေးရုံ',
                  onTap: () {
                    ctrl.setContextMode(TranslateContext.medical);
                    onOpenLive();
                  },
                ),
                const SizedBox(width: 8),
                _ScenarioPill(
                  label: '🚕 တက္ကစီ',
                  onTap: onOpenPhrasebook,
                ),
                const SizedBox(width: 8),
                _ScenarioPill(
                  label: '🍜 စားသောက်ဆိုင်',
                  onTap: onOpenPhrasebook,
                ),
                const SizedBox(width: 8),
                _ScenarioPill(
                  label: '💼 အလုပ်ခွင်',
                  onTap: () {
                    ctrl.setContextMode(TranslateContext.work);
                    onOpenLive();
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // 4. Recent Activities Header
          Row(
            children: [
              const Text(
                'မကြာသေးမီ',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: SakarColors.textPrimary,
                ),
              ),
              const Spacer(),
              TextButton(
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                ),
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => Scaffold(
                        appBar: AppBar(title: const Text('ဘာသာပြန် မှတ်တမ်း')),
                        body: const HistoryScreen(),
                      ),
                    ),
                  );
                },
                child: const Text(
                  'အားလုံးကြည့်',
                  style: TextStyle(
                    fontSize: 12,
                    color: SakarColors.jadeGlow,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),

          // Recent SQLite translations (2 full cards fit comfortably above dock)
          FutureBuilder<List<HistoryItem>>(
            future: db.getHistory(limit: 3),
            builder: (context, snap) {
              final items = (snap.data ?? const <HistoryItem>[]).take(3).toList();
              if (items.isEmpty) {
                return Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 20,
                  ),
                  decoration: BoxDecoration(
                    color: SakarColors.foreignCard,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: SakarColors.subtleBorder,
                      width: 0.5,
                    ),
                  ),
                  child: const Column(
                    children: [
                      Icon(
                        Icons.history_toggle_off_rounded,
                        size: 28,
                        color: SakarColors.textMuted,
                      ),
                      SizedBox(height: 8),
                      Text(
                        'ဘာသာပြန် မှတ်တမ်း မရှိသေးပါ',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w500,
                          color: SakarColors.textSecondary,
                        ),
                      ),
                      SizedBox(height: 3),
                      Text(
                        'LIVE စကားပြန် သို့မဟုတ် အပေါ်မှ အခြေအနေတစ်ခု ရွေးစတင်ပါ',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 12,
                          color: SakarColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                );
              }
              return Column(
                children: items.map((item) {
                  final source = AppLanguages.byApiCode(item.sourceLang);
                  final target = AppLanguages.byApiCode(item.targetLang);
                  final speakText = target.supportsNativeTts
                      ? item.translatedText
                      : (source.supportsNativeTts ? item.sourceText : null);
                  final speakLang = target.supportsNativeTts
                      ? target
                      : (source.supportsNativeTts ? source : null);

                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: SakarColors.foreignCard,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: SakarColors.subtleBorder,
                          width: 0.5,
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  item.sourceText,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 13.5,
                                    color: SakarColors.textSecondary,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  item.translatedText,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w500,
                                    color: SakarColors.jadeGlow,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (speakText != null && speakLang != null)
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(
                                minWidth: 36,
                                minHeight: 36,
                              ),
                              icon: const Icon(
                                Icons.volume_up_outlined,
                                size: 20,
                                color: SakarColors.jadeGlow,
                              ),
                              onPressed: () =>
                                  ctrl.speakPhrase(speakText, speakLang),
                            ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _ScenarioPill extends StatelessWidget {
  final String label;
  final VoidCallback onTap;

  const _ScenarioPill({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: SakarColors.burmeseCard,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: SakarColors.subtleBorder, width: 0.5),
        ),
        child: Text(
          label,
          style: const TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w500,
            color: SakarColors.textPrimary,
          ),
        ),
      ),
    );
  }
}

class _BentoSmallCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _BentoSmallCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color: SakarColors.foreignCard,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: SakarColors.subtleBorder, width: 0.5),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                Icon(icon, color: SakarColors.jadeGlow, size: 22),
                const Spacer(),
                const Icon(
                  Icons.chevron_right_rounded,
                  size: 18,
                  color: SakarColors.textSecondary,
                ),
              ],
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: SakarColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 11,
                    color: SakarColors.textSecondary,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
