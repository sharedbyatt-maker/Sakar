import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import '../../core/languages.dart';
import '../../core/sakar_theme.dart';
import '../../data/local_db.dart';
import '../../data/translate_api.dart';
import '../../services/ocr_service.dart';
import '../../state/translator_controller.dart';
import '../widgets/understand_sheet.dart';

class OcrScreen extends ConsumerStatefulWidget {
  const OcrScreen({super.key});

  @override
  ConsumerState<OcrScreen> createState() => _OcrScreenState();
}

class _OcrScreenState extends ConsumerState<OcrScreen> {
  final ImagePicker _picker = ImagePicker();
  final OcrService _ocr = OcrService();
  final TextEditingController _sourceController = TextEditingController();

  AppLanguage _sourceLang = AppLanguages.thai;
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
      if (OcrService.usesCloudVision(_sourceLang)) {
        final bytes = await File(picked.path).readAsBytes();
        final b64 = base64Encode(bytes);
        final res = await ref.read(translateApiProvider).translateImage(
              imageBase64: b64,
              from: _sourceLang.apiCode,
              to: _targetLang.apiCode,
            );
        if (!mounted) return;
        _sourceController.text = res.extracted;
        if (res.extracted.isEmpty && res.translated.isEmpty) {
          setState(() {
            _isProcessing = false;
            _error = 'ဓာတ်ပုံထဲတွင် စာသား မတွေ့ပါ — ပိုမိုကြည်လင်စွာ ပြန်ရိုက်ကြည့်ပါ။';
          });
          return;
        }
        setState(() {
          _translatedText = res.translated;
          _fromCache = false;
          _isProcessing = false;
        });
        if (res.translated.isNotEmpty) {
          await ref.read(localDbProvider).addHistory(
                HistoryItem(
                  sourceLang: _sourceLang.apiCode,
                  targetLang: _targetLang.apiCode,
                  sourceText: res.extracted,
                  translatedText: res.translated,
                  createdAt: DateTime.now().millisecondsSinceEpoch,
                ),
              );
          ref.read(adServiceProvider).recordCompletedTurn(isBusy: false);
        }
        return;
      }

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
    final allTargets = [
      AppLanguages.myanmar,
      ...AppLanguages.foreignLanguages,
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('ကင်မရာ / ဓာတ်ပုံ ဘာသာပြန်'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(14, 6, 14, 20),
        children: [
          // Sleek Language Selector Card
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<AppLanguage>(
                      initialValue: _sourceLang,
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: 'မူရင်း',
                        filled: true,
                        fillColor: SakarColors.slateElevated,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none,
                        ),
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                      ),
                      items: OcrService.supportedSourceLanguages
                          .map(
                            (lang) => DropdownMenuItem(
                              value: lang,
                              child: Text(
                                '${lang.flag} ${lang.burmeseName}',
                                overflow: TextOverflow.ellipsis,
                              ),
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
                    child: Icon(
                      Icons.arrow_forward_rounded,
                      color: SakarColors.jadeGlow,
                      size: 20,
                    ),
                  ),
                  Expanded(
                    child: DropdownButtonFormField<AppLanguage>(
                      initialValue: _targetLang,
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: 'ဘာသာပြန်',
                        filled: true,
                        fillColor: SakarColors.slateElevated,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none,
                        ),
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                      ),
                      items: allTargets
                          .map(
                            (lang) => DropdownMenuItem(
                              value: lang,
                              child: Text(
                                '${lang.flag} ${lang.burmeseName}',
                                overflow: TextOverflow.ellipsis,
                              ),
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
            ),
          ),
          const SizedBox(height: 12),

          // Crisp Single-line Camera & Gallery buttons
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: SakarColors.sakarJade,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    textStyle: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  onPressed: _isProcessing
                      ? null
                      : () => _pickAndScan(ImageSource.camera),
                  icon: const Icon(Icons.camera_alt_rounded, size: 20),
                  label: const Text('ကင်မရာ'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: const BorderSide(color: SakarColors.hairlineDark),
                    backgroundColor: SakarColors.slateSurface,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    textStyle: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  onPressed: _isProcessing
                      ? null
                      : () => _pickAndScan(ImageSource.gallery),
                  icon: const Icon(Icons.photo_library_rounded, size: 20),
                  label: const Text('ဓာတ်ပုံရွေး'),
                ),
              ),
            ],
          ),

          if (_imagePath != null) ...[
            const SizedBox(height: 14),
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: Image.file(
                File(_imagePath!),
                height: 160,
                width: double.infinity,
                fit: BoxFit.cover,
              ),
            ),
          ],

          if (_isProcessing) ...[
            const SizedBox(height: 14),
            const LinearProgressIndicator(
              minHeight: 3,
              color: SakarColors.jadeGlow,
              backgroundColor: SakarColors.slateElevated,
            ),
          ],

          if (_error != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: SakarColors.recordingCoral.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: SakarColors.recordingCoral.withValues(alpha: 0.5),
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.error_outline_rounded,
                    color: SakarColors.recordingCoral,
                    size: 20,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _error!,
                      style: const TextStyle(color: Colors.white, fontSize: 13),
                    ),
                  ),
                ],
              ),
            ),
          ],

          const SizedBox(height: 14),
          TextField(
            controller: _sourceController,
            maxLines: 4,
            decoration: InputDecoration(
              labelText: 'ဖတ်ယူရရှိသော စာသား (ပြင်ဆင်နိုင်သည်)',
              filled: true,
              fillColor: SakarColors.slateSurface,
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: const BorderSide(color: SakarColors.hairlineDark),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: const BorderSide(color: SakarColors.jadeGlow),
              ),
              suffixIcon: IconButton(
                tooltip: 'ဘာသာပြန်မယ်',
                icon: const Icon(
                  Icons.translate_rounded,
                  color: SakarColors.jadeGlow,
                ),
                onPressed: _isProcessing ? null : _translateCurrentText,
              ),
            ),
          ),

          if (_translatedText.isNotEmpty) ...[
            const SizedBox(height: 14),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          '${_targetLang.flag} ${_targetLang.burmeseName}',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: Colors.white70,
                          ),
                        ),
                        const Spacer(),
                        if (_fromCache)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: SakarColors.cacheMint.withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Text(
                              'Cached',
                              style: TextStyle(
                                color: SakarColors.cacheMint,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        IconButton(
                          tooltip: 'AI ရှင်းပြပေးပါ',
                          icon: const Icon(
                            Icons.lightbulb_outline_rounded,
                            size: 20,
                            color: SakarColors.warmAmber,
                          ),
                          onPressed: () => showUnderstandSheet(
                            context,
                            ref,
                            text: _sourceController.text.trim().isNotEmpty
                                ? _sourceController.text.trim()
                                : _translatedText,
                          ),
                        ),
                        IconButton(
                          tooltip: 'ကူးယူမယ်',
                          icon: const Icon(Icons.copy_outlined, size: 20),
                          onPressed: () {
                            Clipboard.setData(
                              ClipboardData(text: _translatedText),
                            );
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('စာသား ကူးယူပြီးပါပြီ'),
                              ),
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
                    const Divider(height: 14),
                    SelectableText(
                      _translatedText,
                      style: TextStyle(
                        fontSize: 20,
                        height: 1.5,
                        fontWeight: FontWeight.w600,
                        color: _targetLang.apiCode == 'my'
                            ? SakarColors.amberSubtitle
                            : Colors.white,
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
