import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/languages.dart';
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
          return Material(
            color: SakarColors.foreignCard,
            borderRadius: BorderRadius.circular(16),
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => FullscreenCardScreen(
                      text: targetText,
                      language: foreignLang,
                    ),
                  ),
                );
              },
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: SakarColors.subtleBorder,
                    width: 0.5,
                  ),
                ),
                padding: const EdgeInsets.fromLTRB(16, 12, 10, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            myText,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: SakarColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            targetText,
                            style: const TextStyle(
                              fontSize: 15.5,
                              color: SakarColors.jadeTint,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: 'အသံထွက်ရန်',
                      icon: const Icon(
                        Icons.volume_up_outlined,
                        color: SakarColors.textSecondary,
                        size: 21,
                      ),
                      onPressed: () => ctrl.speakPhrase(targetText, foreignLang),
                    ),
                    const Icon(
                      Icons.chevron_right_rounded,
                      color: SakarColors.textMuted,
                      size: 20,
                    ),
                  ],
                ),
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
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
                  child: Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'အသုံးများသော စကားစုများ',
                          overflow: TextOverflow.ellipsis,
                          maxLines: 1,
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: SakarColors.textPrimary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      PopupMenuButton<AppLanguage>(
                        tooltip: 'ဘာသာစကား ပြောင်းရန်',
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
                                    fontWeight:
                                        lang.apiCode == foreignLang.apiCode
                                            ? FontWeight.w700
                                            : FontWeight.w500,
                                    color: lang.apiCode == foreignLang.apiCode
                                        ? SakarColors.jadeGlow
                                        : SakarColors.textPrimary,
                                  ),
                                ),
                              ),
                            )
                            .toList(),
                        child: Container(
                          padding: const EdgeInsets.fromLTRB(10, 5, 6, 5),
                          decoration: BoxDecoration(
                            color: SakarColors.foreignCard,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: SakarColors.subtleBorder,
                              width: 0.5,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                '${foreignLang.flag} ${foreignLang.shortCode}',
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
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
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 0, 14, 6),
                  child: TextField(
                    onChanged: (v) => setState(() => _query = v),
                    decoration: InputDecoration(
                      prefixIcon: const Icon(
                        Icons.search,
                        size: 20,
                        color: SakarColors.textMuted,
                      ),
                      hintText: 'စကားစု ရှာဖွေရန် (ဥပမာ Taxi, ဆေးရုံ)…',
                      hintStyle: const TextStyle(
                        color: SakarColors.textMuted,
                        fontSize: 13,
                      ),
                      isDense: true,
                      filled: true,
                      fillColor: SakarColors.foreignCard,
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: const BorderSide(
                          color: SakarColors.subtleBorder,
                          width: 0.5,
                        ),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide:
                            const BorderSide(color: SakarColors.jadeGlow),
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
                              style: TextStyle(color: SakarColors.textSecondary),
                            ),
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.fromLTRB(
                              14,
                              10,
                              14,
                              SakarColors.dockClearance,
                            ),
                            itemCount: searchResults.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: 10),
                            itemBuilder: (_, i) =>
                                buildPhraseCard(searchResults[i]),
                          ),
                  )
                else ...[
                  TabBar(
                    isScrollable: true,
                    tabAlignment: TabAlignment.start,
                    padding: EdgeInsets.zero,
                    labelPadding: const EdgeInsets.symmetric(horizontal: 16),
                    dividerColor: SakarColors.subtleBorder,
                    indicatorColor: SakarColors.jadeGlow,
                    labelColor: SakarColors.jadeGlow,
                    unselectedLabelColor: SakarColors.textSecondary,
                    tabs: categories.map((c) => Tab(text: c.titleMy)).toList(),
                  ),
                  Expanded(
                    child: TabBarView(
                      children: categories.map((cat) {
                        return ListView.separated(
                          padding: const EdgeInsets.fromLTRB(
                            14,
                            12,
                            14,
                            SakarColors.dockClearance,
                          ),
                          itemCount: cat.phrases.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 10),
                          itemBuilder: (_, i) =>
                              buildPhraseCard(cat.phrases[i]),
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
