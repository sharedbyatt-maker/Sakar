import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/sakar_theme.dart';
import '../../data/phrasebook_repo.dart';
import '../../state/translator_controller.dart';
import 'fullscreen_card.dart';

class PhrasebookScreen extends ConsumerStatefulWidget {
  const PhrasebookScreen({super.key});

  @override
  ConsumerState<PhrasebookScreen> createState() => _PhrasebookScreenState();
}

class _PhrasebookScreenState extends ConsumerState<PhrasebookScreen> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final foreignLang = ref.watch(
      translatorControllerProvider.select((s) => s.foreignLang),
    );
    final ctrl = ref.read(translatorControllerProvider.notifier);

    return FutureBuilder<List<PhraseCategory>>(
      future: ref.read(phrasebookRepoProvider).load(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final categories = snapshot.data!;
        final q = _query.trim().toLowerCase();

        Widget buildPhraseCard(PhraseItem item) {
          final myText = item.textFor('my');
          final targetText = item.textFor(foreignLang.apiCode);
          return Card(
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 6,
              ),
              title: Text(
                myText,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
              subtitle: Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  targetText,
                  style: const TextStyle(
                    fontSize: 16,
                    color: SakarColors.jadeTint,
                  ),
                ),
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    tooltip: 'အသံထွက်ရန်',
                    icon: const Icon(Icons.volume_up_rounded),
                    onPressed: () => ctrl.speakPhrase(targetText, foreignLang),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    tooltip: 'မျက်နှာပြင်အပြည့်',
                    icon: const Icon(Icons.fullscreen_rounded),
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => FullscreenCardScreen(
                            text: targetText,
                            language: foreignLang,
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          );
        }

        final searchResults = q.isEmpty
            ? const <PhraseItem>[]
            : categories
                .expand((c) => c.phrases)
                .where(
                  (p) =>
                      p.textFor('my').toLowerCase().contains(q) ||
                      p.textFor(foreignLang.apiCode).toLowerCase().contains(q),
                )
                .toList();

        return DefaultTabController(
          length: categories.length,
          child: Container(
            decoration: SakarColors.topGlowBackground,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                  child: Row(
                    children: [
                      const Text(
                        'အသုံးများသော စကားစုများ',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: SakarColors.textPrimary,
                        ),
                      ),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: SakarColors.slateSurface,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: SakarColors.hairlineDark),
                        ),
                        child: Text(
                          foreignLang.shortCode,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: SakarColors.jadeGlow,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
                child: TextField(
                  onChanged: (v) => setState(() => _query = v),
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.search, size: 20),
                    hintText: 'စကားစု ရှာဖွေရန် (ဥပမာ Taxi, ဆေးရုံ)…',
                    hintStyle: const TextStyle(color: Colors.white38, fontSize: 13),
                    isDense: true,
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
              if (q.isNotEmpty)
                Expanded(
                  child: searchResults.isEmpty
                      ? const Center(
                          child: Text(
                            'ကိုက်ညီသော စကားစု မတွေ့ပါ။',
                            style: TextStyle(color: Colors.white54),
                          ),
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.all(12),
                          itemCount: searchResults.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 8),
                          itemBuilder: (_, i) => buildPhraseCard(searchResults[i]),
                        ),
                )
              else ...[
                TabBar(
                  isScrollable: true,
                  indicatorColor: SakarColors.jadeGlow,
                  labelColor: SakarColors.jadeGlow,
                  unselectedLabelColor: Colors.white60,
                  tabs: categories.map((c) => Tab(text: c.titleMy)).toList(),
                ),
                Expanded(
                  child: TabBarView(
                    children: categories.map((cat) {
                      return ListView.separated(
                        padding: const EdgeInsets.all(12),
                        itemCount: cat.phrases.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (_, i) => buildPhraseCard(cat.phrases[i]),
                      );
                    }).toList(),
                  ),
                ),
              ],
            ],
          ),
          ),
        );
      },
    );
  }
}
