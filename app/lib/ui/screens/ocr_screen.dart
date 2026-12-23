import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import '../../core/languages.dart';
import '../../data/local_db.dart';
import '../../data/translate_api.dart';
import '../../services/ocr_service.dart';
import '../../state/translator_controller.dart';

class OcrScreen extends ConsumerStatefulWidget {
  const OcrScreen({super.key});

  @override
  ConsumerState<OcrScreen> createState() => _OcrScreenState();
}

class _OcrScreenState extends ConsumerState<OcrScreen> {
  final ImagePicker _picker = ImagePicker();
  final OcrService _ocr = OcrService();
  final TextEditingController _sourceController = TextEditingController();

  AppLanguage _sourceLang = AppLanguages.english;
  AppLanguage _targetLang = AppLanguages.myanmar;
  String? _imagePath;
  String _translatedText = '';
  bool _isProcessing = false;
  bool _fromCache = false;
  String? _error;

  @override
  void dispose() {
    _sourceController.dispose();
    super.dispose();
  }

  Future<void> _pickAndScan(ImageSource source) async {
    setState(() {
      _error = null;
    });

    XFile? picked;
    try {
      picked = await _picker.pickImage(
        source: source,
        maxWidth: 1600,
        imageQuality: 85,
      );
    } catch (_) {
      if (mounted) {
        setState(() {
          _error = 'ကင်မရာ သို့မဟုတ် ဓာတ်ပုံ ဖွင့်၍မရပါ — ခွင့်ပြုချက် ပြန်စစ်ပါ။';
        });
      }
      return;
    }
    if (picked == null) return;

    setState(() {
      _imagePath = picked!.path;
      _isProcessing = true;
      _translatedText = '';
      _fromCache = false;
      _error = null;
    });

    try {
      final recognized = await _ocr.recognizeFromPath(picked.path, _sourceLang);
      if (!mounted) return;
      _sourceController.text = recognized;
      if (recognized.isEmpty) {
        setState(() {
          _isProcessing = false;
          _error = 'ဓာတ်ပုံထဲတွင် စာသား မတွေ့ပါ — ပိုမိုကြည်လင်စွာ ပြန်ရိုက်ကြည့်ပါ။';
        });
        return;
      }
      await _translateCurrentText();
    } catch (_) {
      if (mounted) {
        setState(() {
          _isProcessing = false;
          _error = 'စာသားဖတ်ယူရာတွင် အမှားဖြစ်ပွားပါသည် — ပြန်စမ်းကြည့်ပါ။';
        });
      }
    }
  }

  Future<void> _translateCurrentText() async {
    final text = _sourceController.text.trim();
    if (text.isEmpty) return;

    setState(() {
      _isProcessing = true;
      _error = null;
    });

    try {
      final bool wasTruncated = text.length > 500;
      final clipped = wasTruncated ? text.substring(0, 500) : text;
      if (wasTruncated && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'စာသား ၅၀၀ လုံးထက် ကျော်နေသဖြင့် ပထမ ၅၀၀ လုံးကိုသာ ဘာသာပြန်ပါမည်။',
            ),
          ),
        );
      }
      final result = await ref.read(translateApiProvider).translate(
            text: clipped,
            from: _sourceLang.apiCode,
            to: _targetLang.apiCode,
          );
      if (!mounted) return;
      setState(() {
        _translatedText = result.text;
        _fromCache = result.fromCache;
        _isProcessing = false;
      });
      if (result.text.isNotEmpty) {
        await ref.read(localDbProvider).addHistory(
              HistoryItem(
                sourceLang: _sourceLang.apiCode,
                targetLang: _targetLang.apiCode,
                sourceText: clipped,
                translatedText: result.text,
                createdAt: DateTime.now().millisecondsSinceEpoch,
              ),
            );
        ref.read(adServiceProvider).recordCompletedTurn(isBusy: false);
      }
    } on TranslateException catch (e) {
      if (mounted) {
        setState(() {
          _isProcessing = false;
          _error = e.message;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _isProcessing = false;
          _error = 'ဘာသာပြန်ရာတွင် အမှားဖြစ်ပွားပါသည်။';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final allTargets = [
      AppLanguages.myanmar,
      ...AppLanguages.foreignLanguages,
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('ကင်မရာ / ဓာတ်ပုံ ဘာသာပြန်'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Language selector row
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<AppLanguage>(
                  initialValue: _sourceLang,
                  decoration: const InputDecoration(
                    labelText: 'ဓာတ်ပုံထဲက ဘာသာစကား',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  items: OcrService.supportedSourceLanguages
                      .map(
                        (lang) => DropdownMenuItem(
                          value: lang,
                          child: Text('${lang.flag} ${lang.burmeseName}'),
                        ),
                      )
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setState(() => _sourceLang = v);
                  },
                ),
              ),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 8),
                child: Icon(Icons.arrow_forward),
              ),
              Expanded(
                child: DropdownButtonFormField<AppLanguage>(
                  initialValue: _targetLang,
                  decoration: const InputDecoration(
                    labelText: 'ဘာသာပြန်မည့် ဘာသာစကား',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  items: allTargets
                      .map(
                        (lang) => DropdownMenuItem(
                          value: lang,
                          child: Text('${lang.flag} ${lang.burmeseName}'),
                        ),
                      )
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setState(() => _targetLang = v);
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Camera & Gallery buttons
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: _isProcessing ? null : () => _pickAndScan(ImageSource.camera),
                  icon: const Icon(Icons.camera_alt_outlined),
                  label: const Text('ကင်မရာ ရိုက်မယ်'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _isProcessing ? null : () => _pickAndScan(ImageSource.gallery),
                  icon: const Icon(Icons.photo_library_outlined),
                  label: const Text('ဓာတ်ပုံ ရွေးမယ်'),
                ),
              ),
            ],
          ),

          if (_imagePath != null) ...[
            const SizedBox(height: 14),
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.file(
                File(_imagePath!),
                height: 160,
                width: double.infinity,
                fit: BoxFit.cover,
              ),
            ),
          ],

          if (_isProcessing) ...[
            const SizedBox(height: 16),
            const LinearProgressIndicator(),
          ],

          if (_error != null) ...[
            const SizedBox(height: 12),
            Card(
              color: scheme.errorContainer,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Text(
                  _error!,
                  style: TextStyle(color: scheme.onErrorContainer),
                ),
              ),
            ),
          ],

          const SizedBox(height: 16),
          TextField(
            controller: _sourceController,
            maxLines: 4,
            decoration: InputDecoration(
              labelText: 'ဖတ်ယူရရှိသော စာသား (ပြင်ဆင်နိုင်သည်)',
              border: const OutlineInputBorder(),
              suffixIcon: IconButton(
                tooltip: 'ဘာသာပြန်မယ်',
                icon: const Icon(Icons.translate),
                onPressed: _isProcessing ? null : _translateCurrentText,
              ),
            ),
          ),

          if (_translatedText.isNotEmpty) ...[
            const SizedBox(height: 16),
            Card(
              elevation: 0,
              color: scheme.secondaryContainer.withValues(alpha: 0.45),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          '${_targetLang.flag} ${_targetLang.burmeseName}',
                          style: Theme.of(context).textTheme.labelLarge,
                        ),
                        const Spacer(),
                        if (_fromCache)
                          Chip(
                            label: const Text('Cached'),
                            visualDensity: VisualDensity.compact,
                            backgroundColor: scheme.tertiaryContainer,
                          ),
                        IconButton(
                          tooltip: 'ကူးယူမယ်',
                          icon: const Icon(Icons.copy_outlined, size: 20),
                          onPressed: () {
                            Clipboard.setData(ClipboardData(text: _translatedText));
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('စာသား ကူးယူပြီးပါပြီ')),
                            );
                          },
                        ),
                        if (_targetLang.supportsNativeTts)
                          IconButton(
                            tooltip: 'အသံဖွင့်မယ်',
                            icon: const Icon(Icons.volume_up_outlined, size: 20),
                            onPressed: () {
                              ref.read(voiceServiceProvider).speak(
                                    text: _translatedText,
                                    language: _targetLang,
                                  );
                            },
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    SelectableText(
                      _translatedText,
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            height: 1.5,
                          ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
