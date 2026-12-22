import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/phrasebook_repo.dart';
import '../../state/translator_controller.dart';
import 'fullscreen_card.dart';

class PhrasebookScreen extends ConsumerWidget {
  const PhrasebookScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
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
        return DefaultTabController(
          length: categories.length,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                child: Row(
                  children: [
                    const Text(
                      'အသုံးများသော စကားစုများ',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                    const Spacer(),
                    Chip(label: Text('${foreignLang.flag} ${foreignLang.shortCode}')),
                  ],
                ),
              ),
              TabBar(
                isScrollable: true,
                tabs: categories.map((c) => Tab(text: c.titleMy)).toList(),
              ),
              Expanded(
                child: TabBarView(
                  children: categories.map((cat) {
                    return ListView.separated(
                      padding: const EdgeInsets.all(12),
                      itemCount: cat.phrases.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (context, index) {
                        final item = cat.phrases[index];
                        final myText = item.textFor('my');
                        final targetText = item.textFor(foreignLang.apiCode);
                        return Card(
                          child: ListTile(
                            title: Text(
                              myText,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            subtitle: Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: Text(
                                targetText,
                                style: const TextStyle(
                                  fontSize: 17,
                                  color: Color(0xFF80CBC4),
                                ),
                              ),
                            ),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  tooltip: 'အသံထွက်ရန်',
                                  icon: const Icon(Icons.volume_up),
                                  onPressed: () =>
                                      ctrl.speakPhrase(targetText, foreignLang),
                                ),
                                IconButton(
                                  tooltip: 'မျက်နှာပြင်အပြည့်',
                                  icon: const Icon(Icons.fullscreen),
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
                      },
                    );
                  }).toList(),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
