import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/sakar_theme.dart';
import '../../data/translate_api.dart';
import '../../state/translator_controller.dart';

/// Opens the AI Understand Mode bottom sheet to explain a foreign/Burmese message or document.
Future<void> showUnderstandSheet(
  BuildContext context,
  WidgetRef ref, {
  required String text,
  String contextMode = 'daily',
}) async {
  if (text.trim().isEmpty) return;
  if (ref.read(voiceServiceProvider).offlineOnly) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('AI ရှင်းပြချက်အတွက် အွန်လိုင်းမုဒ် လိုအပ်ပါတယ်။')));
    return;
  }
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: SakarColors.slateSurface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    ),
    builder: (_) => _UnderstandSheetBody(
      text: text,
      contextMode: contextMode,
    ),
  );
}

class _UnderstandSheetBody extends ConsumerStatefulWidget {
  final String text;
  final String contextMode;

  const _UnderstandSheetBody({
    required this.text,
    required this.contextMode,
  });

  @override
  ConsumerState<_UnderstandSheetBody> createState() =>
      _UnderstandSheetBodyState();
}

class _UnderstandSheetBodyState extends ConsumerState<_UnderstandSheetBody> {
  UnderstandResult? _result;
  String? _error;
  bool _loading = true;
  bool _quotaBlocked = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final ads = ref.read(adServiceProvider);
    if (!await ads.canUseUnderstand()) {
      if (mounted) {
        setState(() {
          _quotaBlocked = true;
          _loading = false;
        });
      }
      return;
    }
    try {
      final res = await ref.read(translateApiProvider).understandText(
            text: widget.text,
            context: widget.contextMode,
          );
      await ads.consumeUnderstandUse();
      if (mounted) {
        setState(() {
          _result = res;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _loading = false;
        });
      }
    }
  }

  Future<void> _unlockWithRewardedAd() async {
    final ads = ref.read(adServiceProvider);
    final shown = await ads.showRewarded(
      onEarned: () async {
        await ads.grantUnderstandUnlock();
        if (mounted) {
          setState(() {
            _quotaBlocked = false;
            _loading = true;
            _error = null;
          });
          await _load();
        }
      },
    );
    if (!shown && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('ဗီဒီယိုကြော်ငြာ အဆင်သင့်မဖြစ်သေးပါ — ခဏနေမှ ပြန်စမ်းပါ။'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 22),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.lightbulb_rounded,
                    color: SakarColors.warmAmber,
                    size: 22,
                  ),
                  const SizedBox(width: 8),
                  const Text(
                    'AI ရှင်းပြချက် (Understand Mode)',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                  const Spacer(),
                  IconButton(
                    icon: const Icon(Icons.close, size: 20),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const Divider(),
              if (_loading)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 32),
                  child: Center(
                    child: CircularProgressIndicator(color: SakarColors.jadeGlow),
                  ),
                )
              else if (_quotaBlocked)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 18),
                  child: Column(
                    children: [
                      const Icon(
                        Icons.auto_awesome_outlined,
                        color: SakarColors.jadeGlow,
                        size: 36,
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'ယနေ့ AI ရှင်းပြချက် အခမဲ့ ၃ ခါ ပြည့်သွားပါပြီ',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: SakarColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'ဗီဒီယိုကြော်ငြာ ၁ ခုကြည့်ပြီး ၂ နာရီ အကန့်အသတ်မရှိ အသုံးပြုနိုင်ပါသည်',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13,
                          height: 1.5,
                          color: SakarColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 18),
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: SakarColors.sakarJade,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 12,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(24),
                          ),
                        ),
                        onPressed: _unlockWithRewardedAd,
                        icon: const Icon(Icons.play_circle_outline_rounded),
                        label: const Text(
                          'ဗီဒီယိုကြည့်ပြီး ၂ နာရီ ဖွင့်မည်',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                )
              else if (_error != null)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: Text(
                    _error!,
                    style: const TextStyle(color: SakarColors.recordingCoral),
                  ),
                )
              else if (_result != null) ...[
                _Section(
                  icon: Icons.summarize_outlined,
                  color: SakarColors.jadeGlow,
                  title: 'ဘာပြောထားလဲ',
                  body: _result!.summary,
                ),
                if (_result!.actions.isNotEmpty)
                  _BulletSection(
                    icon: Icons.check_circle_outline,
                    color: SakarColors.cobaltGlow,
                    title: 'ဘာလုပ်ဖို့ လိုလဲ',
                    items: _result!.actions,
                  ),
                if (_result!.deadline.isNotEmpty)
                  _Section(
                    icon: Icons.schedule_rounded,
                    color: SakarColors.warmAmber,
                    title: 'ရက်စွဲ / နောက်ဆုံးရက်',
                    body: _result!.deadline,
                  ),
                if (_result!.warnings.isNotEmpty)
                  _BulletSection(
                    icon: Icons.warning_amber_rounded,
                    color: SakarColors.recordingCoral,
                    title: 'သတိထားရမည့်အချက်များ',
                    items: _result!.warnings,
                  ),
                if (_result!.disclaimer.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: SakarColors.warmAmber.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: SakarColors.warmAmber.withValues(alpha: 0.45),
                      ),
                    ),
                    child: Text(
                      '⚠️ ${_result!.disclaimer}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: SakarColors.amberSubtitle,
                      ),
                    ),
                  ),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String body;

  const _Section({
    required this.icon,
    required this.color,
    required this.title,
    required this.body,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: color, size: 17),
              const SizedBox(width: 6),
              Text(
                title,
                style: TextStyle(
                  color: color,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            body,
            style: const TextStyle(fontSize: 15, height: 1.5, color: Colors.white),
          ),
        ],
      ),
    );
  }
}

class _BulletSection extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final List<String> items;

  const _BulletSection({
    required this.icon,
    required this.color,
    required this.title,
    required this.items,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: color, size: 17),
              const SizedBox(width: 6),
              Text(
                title,
                style: TextStyle(
                  color: color,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          ...items.map(
            (item) => Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text(
                '• $item',
                style: const TextStyle(
                  fontSize: 14,
                  height: 1.45,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
