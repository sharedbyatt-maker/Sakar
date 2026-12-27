import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/languages.dart';
import '../../core/sakar_theme.dart';
import '../../data/local_db.dart';
import '../../state/translator_controller.dart';

class HistoryScreen extends ConsumerStatefulWidget {
  const HistoryScreen({super.key});

  @override
  ConsumerState<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends ConsumerState<HistoryScreen> {
  String _query = '';
  int _limit = 200;
  bool _favoritesOnly = false;

  @override
  Widget build(BuildContext context) {
    final db = ref.read(localDbProvider);
    final ctrl = ref.read(translatorControllerProvider.notifier);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
          child: TextField(
            onChanged: (val) => setState(() => _query = val),
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search),
              hintText: 'မှတ်တမ်း ရှာဖွေရန်…',
              filled: true,
              fillColor: SakarColors.slateElevated,
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: SakarColors.hairlineDark),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: SakarColors.jadeGlow),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
          child: Row(
            children: [
              ChoiceChip(
                label: const Text('အားလုံး'),
                selected: !_favoritesOnly,
                onSelected: (_) => setState(() => _favoritesOnly = false),
              ),
              const SizedBox(width: 8),
              ChoiceChip(
                label: const Text('⭐ အကြိုက်ဆုံး'),
                selected: _favoritesOnly,
                onSelected: (_) => setState(() => _favoritesOnly = true),
              ),
            ],
          ),
        ),
        Expanded(
          child: FutureBuilder<List<HistoryItem>>(
            future: db.getHistory(query: _query, favoritesOnly: _favoritesOnly, limit: _limit),
            builder: (context, snapshot) {
              if (!snapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              final items = snapshot.data!;
              if (items.isEmpty) {
                return Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        _favoritesOnly
                            ? Icons.star_border_rounded
                            : Icons.history_rounded,
                        size: 48,
                        color: Colors.white24,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        _favoritesOnly
                            ? 'အကြိုက်ဆုံး မှတ်တမ်း မရှိသေးပါ။'
                            : 'ဘာသာပြန် မှတ်တမ်း မရှိသေးပါ။',
                        style: const TextStyle(
                          color: Colors.white60,
                          fontSize: 15,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'တိုက်ရိုက် သို့မဟုတ် ကင်မရာ ဘာသာပြန်များ ဒီမှာ ပေါ်ပါမည်',
                        style: TextStyle(color: Colors.white38, fontSize: 12),
                      ),
                    ],
                  ),
                );
              }
              return ListView.separated(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 112),
                itemCount: items.length + (items.length == _limit ? 1 : 0),
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (context, index) {
                  if (index == items.length) {
                    return TextButton(onPressed: () => setState(() => _limit += 200),
                      child: const Text('ထပ်ကြည့်ရန်'));
                  }
                  final item = items[index];
                  final targetLang = AppLanguages.byApiCode(item.targetLang);
                  return Card(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(14, 12, 8, 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.sourceText,
                            style: const TextStyle(
                              fontSize: 14,
                              color: Colors.white70,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            item.translatedText,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: SakarColors.amberSubtitle,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              if (targetLang.supportsNativeTts)
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  tooltip: 'အသံဖွင့်ရန်',
                                  icon: const Icon(Icons.volume_up_outlined, size: 19),
                                  onPressed: () => ctrl.speakPhrase(
                                    item.translatedText,
                                    targetLang,
                                  ),
                                ),
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                tooltip: 'Copy ကူးရန်',
                                icon: const Icon(Icons.copy_outlined, size: 18),
                                onPressed: () {
                                  Clipboard.setData(
                                    ClipboardData(text: item.translatedText),
                                  );
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text('စာသား Copy ကူးပြီးပါပြီ'),
                                      duration: Duration(seconds: 1),
                                    ),
                                  );
                                },
                              ),
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                tooltip: 'အကြိုက်ဆုံး',
                                icon: Icon(
                                  item.isFavorite
                                      ? Icons.star_rounded
                                      : Icons.star_border_rounded,
                                  color: item.isFavorite
                                      ? SakarColors.warmAmber
                                      : null,
                                  size: 20,
                                ),
                                onPressed: item.id == null
                                    ? null
                                    : () async {
                                        await db.toggleFavorite(
                                          item.id!,
                                          !item.isFavorite,
                                        );
                                        if (mounted) setState(() {});
                                      },
                              ),
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                tooltip: 'ဖျက်ရန်',
                                icon: const Icon(
                                  Icons.delete_outline_rounded,
                                  size: 19,
                                  color: Colors.white54,
                                ),
                                onPressed: item.id == null
                                    ? null
                                    : () async {
                                        await db.deleteHistory(item.id!);
                                        if (mounted) setState(() {});
                                      },
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }
}
