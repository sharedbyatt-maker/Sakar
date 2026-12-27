import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/burmese_text.dart';
import '../../core/sakar_theme.dart';
import '../../state/translator_controller.dart';

class DictionaryScreen extends ConsumerStatefulWidget {
  const DictionaryScreen({super.key});
  @override
  ConsumerState<DictionaryScreen> createState() => _DictionaryScreenState();
}

class _DictionaryScreenState extends ConsumerState<DictionaryScreen> {
  final source = TextEditingController();
  final target = TextEditingController();
  bool reverse = false;

  @override
  void dispose() {
    source.dispose();
    target.dispose();
    super.dispose();
  }

  Future<void> save(String key, String? value) async {
    final terms = ref.read(translateApiProvider).dictionary;
    final prefs = await SharedPreferences.getInstance();
    if (value == null) {
      if (await prefs.remove(key)) terms.remove(key);
    } else if (await prefs.setString(key, value)) {
      terms[key] = value;
      source.clear();
      target.clear();
    }
    if (mounted) setState(() {});
  }

  InputDecoration _fieldDecoration(String label) {
    return InputDecoration(
      labelText: label,
      labelStyle: const TextStyle(
        fontSize: 13,
        color: SakarColors.textSecondary,
      ),
      counterStyle: const TextStyle(
        fontSize: 11,
        color: SakarColors.textMuted,
      ),
      filled: true,
      fillColor: SakarColors.obsidianCanvas,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(
          color: SakarColors.subtleBorder,
          width: 0.75,
        ),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(
          color: SakarColors.subtleBorder,
          width: 0.75,
        ),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(
          color: SakarColors.jadeGlow,
          width: 1,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final foreign = ref.watch(translatorControllerProvider).foreignLang;
    final lang = foreign.apiCode;
    final pair = reverse ? '$lang:my' : 'my:$lang';
    final pairLabel = reverse
        ? '${foreign.burmeseName} → မြန်မာ'
        : 'မြန်မာ → ${foreign.burmeseName}';
    final prefix = 'term:$pair:';
    final terms = ref.read(translateApiProvider).dictionary;
    final matchingKeys =
        terms.keys.where((k) => k.startsWith(prefix)).toList();

    return Scaffold(
      backgroundColor: SakarColors.obsidianCanvas,
      appBar: AppBar(
        backgroundColor: SakarColors.obsidianCanvas,
        surfaceTintColor: Colors.transparent,
        title: const Text(
          'ကိုယ်ပိုင်အဘိဓာန်',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: SakarColors.textPrimary,
          ),
        ),
      ),
      body: Container(
        decoration: SakarColors.topGlowBackground,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 36),
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: SakarColors.foreignCard,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: SakarColors.subtleBorder,
                  width: 0.75,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'စာသားအတိအကျတူလျှင် ဒီဖုန်းမှာ သိမ်းထားသည့် ဘာသာပြန်ကို သုံးမည်။',
                    style: TextStyle(
                      fontSize: 12.5,
                      height: 1.5,
                      color: SakarColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      style: TextButton.styleFrom(
                        backgroundColor: SakarColors.burmeseCard,
                        foregroundColor: SakarColors.jadeGlow,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20),
                        ),
                      ),
                      onPressed: () {
                        HapticFeedback.selectionClick();
                        setState(() {
                          reverse = !reverse;
                          final old = source.text;
                          source.text = target.text;
                          target.text = old;
                        });
                      },
                      icon: const Icon(Icons.swap_horiz, size: 18),
                      label: Text(
                        pairLabel,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: source,
                    maxLength: 120,
                    style: const TextStyle(
                      fontSize: 14,
                      color: SakarColors.textPrimary,
                    ),
                    decoration: _fieldDecoration('မူရင်းစာ'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: target,
                    maxLength: 240,
                    style: const TextStyle(
                      fontSize: 14,
                      color: SakarColors.textPrimary,
                    ),
                    decoration: _fieldDecoration('ဘာသာပြန်'),
                  ),
                  const SizedBox(height: 12),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: SakarColors.sakarJade,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: () {
                      HapticFeedback.lightImpact();
                      final input = BurmeseText.normalizeMyanmar(source.text);
                      final output = target.text.trim();
                      if (input.isNotEmpty && output.isNotEmpty) {
                        save('$prefix$input', output);
                      }
                    },
                    child: const Text(
                      'သိမ်းမည်',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            Padding(
              padding: const EdgeInsets.only(left: 4, bottom: 8),
              child: Text(
                'သိမ်းထားသော စကားလုံးများ (${matchingKeys.length})',
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: SakarColors.textSecondary,
                ),
              ),
            ),
            if (matchingKeys.isEmpty)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 28,
                ),
                decoration: BoxDecoration(
                  color: SakarColors.foreignCard,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: SakarColors.subtleBorder,
                    width: 0.75,
                  ),
                ),
                child: const Column(
                  children: [
                    Icon(
                      Icons.menu_book_outlined,
                      size: 28,
                      color: SakarColors.textMuted,
                    ),
                    SizedBox(height: 8),
                    Text(
                      'သိမ်းထားသော စကားလုံး မရှိသေးပါ',
                      style: TextStyle(
                        fontSize: 13,
                        color: SakarColors.textMuted,
                      ),
                    ),
                  ],
                ),
              )
            else
              Material(
                color: SakarColors.foreignCard,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                  side: const BorderSide(
                    color: SakarColors.subtleBorder,
                    width: 0.75,
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: [
                    for (var i = 0; i < matchingKeys.length; i++) ...[
                      if (i > 0)
                        const Divider(height: 1, indent: 16, endIndent: 16),
                      ListTile(
                        contentPadding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
                        title: Text(
                          matchingKeys[i].substring(prefix.length),
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: SakarColors.textPrimary,
                          ),
                        ),
                        subtitle: Text(
                          terms[matchingKeys[i]]!,
                          style: const TextStyle(
                            fontSize: 13,
                            color: SakarColors.jadeGlow,
                          ),
                        ),
                        onTap: () {
                          source.text =
                              matchingKeys[i].substring(prefix.length);
                          target.text = terms[matchingKeys[i]]!;
                        },
                        trailing: IconButton(
                          tooltip: 'ဖျက်ရန်',
                          icon: const Icon(
                            Icons.delete_outline,
                            size: 20,
                            color: SakarColors.textSecondary,
                          ),
                          onPressed: () {
                            HapticFeedback.lightImpact();
                            save(matchingKeys[i], null);
                          },
                        ),
                      ),
                    ],
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
