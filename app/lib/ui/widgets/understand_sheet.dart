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

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final res = await ref.read(translateApiProvider).understandText(
            text: widget.text,
            context: widget.contextMode,
          );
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
