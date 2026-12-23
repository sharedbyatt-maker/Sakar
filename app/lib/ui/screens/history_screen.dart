import 'package:flutter/material.dart';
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

  @override
  Widget build(BuildContext context) {
    final db = ref.read(localDbProvider);
    final ctrl = ref.read(translatorControllerProvider.notifier);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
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
        Expanded(
          child: FutureBuilder<List<HistoryItem>>(
            future: db.getHistory(query: _query),
            builder: (context, snapshot) {
              if (!snapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              final items = snapshot.data!;
              if (items.isEmpty) {
                return const Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.history_rounded,
                        size: 48,
                        color: Colors.white24,
                      ),
                      SizedBox(height: 10),
                      Text(
                        'ဘာသာပြန် မှတ်တမ်း မရှိသေးပါ။',
                        style: TextStyle(
                          color: Colors.white60,
                          fontSize: 15,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        'တိုက်ရိုက် သို့မဟုတ် ကင်မရာ ဘာသာပြန်များ ဒီမှာ ပေါ်ပါမည်',
                        style: TextStyle(color: Colors.white38, fontSize: 12),
                      ),
                    ],
                  ),
                );
              }
              return ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                itemCount: items.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (context, index) {
                  final item = items[index];
                  final targetLang = AppLanguages.byApiCode(item.targetLang);
                  return Card(
                    child: ListTile(
                      title: Text(item.sourceText),
                      subtitle: Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          item.translatedText,
                          style: const TextStyle(color: Color(0xFFFFE082)),
                        ),
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (targetLang.supportsNativeTts)
                            IconButton(
                              icon: const Icon(Icons.volume_up),
                              onPressed: () => ctrl.speakPhrase(
                                item.translatedText,
                                targetLang,
                              ),
                            ),
                          IconButton(
                            icon: Icon(
                              item.isFavorite ? Icons.star : Icons.star_border,
                              color: item.isFavorite ? Colors.amber : null,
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
