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

  // null = Auto-Detect (default so any snapped language translates straight to Myanmar)
  AppLanguage? _sourceLang;
  AppLanguage _targetLang = AppLanguages.myanmar;
  String? _detectedLang;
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
    setState(() => _error = null);

    final usesVision = OcrService.usesCloudVisionCode(_sourceLang?.apiCode);
    if (ref.read(voiceServiceProvider).offlineOnly && usesVision) {
      setState(
        () => _error =
            'အလိုအလျောက် / ထိုင်း / မြန်မာ ဓာတ်ပုံဖတ်ရန် အင်တာနက်လိုပါတယ်။ Offline တွင် EN / JP / CN ကို ရွေးဖတ်နိုင်ပါတယ်။',
      );
      return;
    }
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
      _detectedLang = null;
      _isProcessing = true;
      _translatedText = '';
      _fromCache = false;
      _error = null;
    });

    try {
      if (usesVision) {
        final ads = ref.read(adServiceProvider);
        final remaining = await ads.remainingVisionOcrScans();
        if (remaining <= 0) {
          if (!mounted) return;
          setState(() => _isProcessing = false);
          final optIn = await showDialog<bool>(
            context: context,
            builder: (ctx) => AlertDialog(
              backgroundColor: SakarColors.burmeseCard,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
                side: const BorderSide(
                  color: SakarColors.subtleBorder,
                  width: 0.75,
                ),
              ),
              title: const Text(
                'AI Vision OCR',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: SakarColors.textPrimary,
                ),
              ),
              content: const Text(
                'ယနေ့ AI Vision OCR အခမဲ့ ၃ ခါ ပြည့်သွားပါပြီ။ ဗီဒီယိုကြော်ငြာ ၁ ခုကြည့်ပြီး +၅ ခါ ထပ်မံရယူနိုင်ပါသည်။',
                style: TextStyle(
                  fontSize: 13.5,
                  height: 1.5,
                  color: SakarColors.textSecondary,
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(false),
                  child: const Text(
                    'ပိတ်မည်',
                    style: TextStyle(color: SakarColors.textSecondary),
                  ),
                ),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: SakarColors.sakarJade,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: () => Navigator.of(ctx).pop(true),
                  child: const Text('ဗီဒီယိုကြည့်ပြီး +၅ ခါ ယူမည်'),
                ),
              ],
            ),
          );
          if (optIn != true || !mounted) return;
          final imagePath = picked.path;
          final shown = await ads.showRewarded(
            onEarned: () async {
              await ads.grantVisionOcrBonus();
              if (mounted) {
                await _runVisionOcr(imagePath);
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
          return;
        }
        await _runVisionOcr(picked.path);
        return;
      }

      final recognized = await _ocr.recognizeFromPath(picked.path, _sourceLang!);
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

  Future<void> _runVisionOcr(String imagePath) async {
    setState(() {
      _isProcessing = true;
      _error = null;
    });
    try {
      final ads = ref.read(adServiceProvider);
      final bytes = await File(imagePath).readAsBytes();
      if (!mounted) return;
      final b64 = base64Encode(bytes);
      final res = await ref.read(translateApiProvider).translateImage(
            imageBase64: b64,
            from: _sourceLang?.apiCode ?? 'auto',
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
      await ads.consumeVisionOcrScan();
      setState(() {
        _translatedText = res.translated;
        _detectedLang = res.detectedLang;
        _fromCache = false;
        _isProcessing = false;
      });
      if (res.translated.isNotEmpty) {
        if (!ref.read(translateApiProvider).privateMode) {
          await ref.read(localDbProvider).addHistory(
              HistoryItem(
                sourceLang: res.detectedLang ?? _sourceLang?.apiCode ?? 'auto',
                targetLang: _targetLang.apiCode,
                sourceText: res.extracted,
                translatedText: res.translated,
                createdAt: DateTime.now().millisecondsSinceEpoch,
              ),
            );
        }
        ads.recordCompletedTurn(isBusy: false);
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
      final bool wasTruncated = text.length > 2000;
      final clipped = wasTruncated ? text.substring(0, 2000) : text;
      if (wasTruncated && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'စာသား ၂၀၀၀ လုံးထက် ကျော်နေသဖြင့် ပထမ ၂၀၀၀ လုံးကိုသာ ဘာသာပြန်ပါမည်။',
            ),
          ),
        );
      }
      final st = ref.read(translatorControllerProvider);
      final result = await ref.read(translateApiProvider).translate(
            text: clipped,
            from: _sourceLang?.apiCode ?? 'auto',
            to: _targetLang.apiCode,
            context: st.contextMode.apiValue,
            tone: st.toneMode,
            speakerGender: st.speakerGender,
            spokenBurmese: st.spokenBurmese,
            forceOffline: st.offlineModeOnly,
          );
      if (!mounted) return;
      setState(() {
        _translatedText = result.text;
        _detectedLang = result.detectedLang ?? _detectedLang;
        _fromCache = result.fromCache;
        _isProcessing = false;
      });
      if (result.text.isNotEmpty) {
        if (!ref.read(translateApiProvider).privateMode) {
          await ref.read(localDbProvider).addHistory(
              HistoryItem(
                sourceLang: result.detectedLang ?? _sourceLang?.apiCode ?? 'auto',
                targetLang: _targetLang.apiCode,
                sourceText: clipped,
                translatedText: result.text,
                createdAt: DateTime.now().millisecondsSinceEpoch,
              ),
            );
        }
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
    final usesVision = OcrService.usesCloudVisionCode(_sourceLang?.apiCode);
    final badgeText = _sourceLang == null
        ? (_detectedLang != null
            ? 'Auto · ${AppLanguages.byApiCode(_detectedLang!).burmeseName}'
            : 'Auto · AI Vision')
        : (usesVision ? 'AI Vision' : 'Offline · On-Device');

    return Container(
      decoration: SakarColors.topGlowBackground,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 112),
        children: [
          // 1. Compact Header
          Row(
            children: [
              const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Snap & Explain',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.3,
                      color: SakarColors.textPrimary,
                    ),
                  ),
                  SizedBox(height: 2),
                  Text(
                    'ဆိုင်းဘုတ်၊ စာရွက်၊ Menu ဓာတ်ပုံ ဘာသာပြန်',
                    style: TextStyle(
                      fontSize: 12,
                      color: SakarColors.textSecondary,
                    ),
                  ),
                ],
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: SakarColors.slateSurface,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: SakarColors.hairlineDark),
                ),
                child: Text(
                  badgeText,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: SakarColors.jadeGlow,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // 2. Clean Language Pair Pill (Zero overlapping labels!)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            decoration: BoxDecoration(
              color: SakarColors.slateSurface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: SakarColors.hairlineDark),
            ),
            child: Row(
              children: [
                Expanded(
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<AppLanguage?>(
                      value: _sourceLang,
                      isExpanded: true,
                      dropdownColor: SakarColors.slateElevated,
                      iconEnabledColor: SakarColors.textSecondary,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: SakarColors.textPrimary,
                      ),
                      items: [
                        const DropdownMenuItem<AppLanguage?>(
                          value: null,
                          child: Text(
                            'အလိုအလျောက် (Auto)',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        ...OcrService.supportedSourceLanguages.map(
                          (lang) => DropdownMenuItem<AppLanguage?>(
                            value: lang,
                            child: Text(lang.burmeseName),
                          ),
                        ),
                      ],
                      onChanged: (v) {
                        setState(() {
                          _sourceLang = v;
                          _detectedLang = null;
                        });
                      },
                    ),
                  ),
                ),
                if (_sourceLang == null)
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 10),
                    child: Icon(
                      Icons.arrow_forward_rounded,
                      color: SakarColors.jadeGlow,
                      size: 20,
                    ),
                  )
                else
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    tooltip: 'ဘာသာစကား ပြောင်းလဲရန်',
                    icon: const Icon(
                      Icons.swap_horiz_rounded,
                      color: SakarColors.jadeGlow,
                      size: 22,
                    ),
                    onPressed: () => setState(() {
                      final tmp = _sourceLang!;
                      _sourceLang = _targetLang;
                      _targetLang = tmp;
                      _detectedLang = null;
                    }),
                  ),
                Expanded(
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<AppLanguage>(
                      value: _targetLang,
                      isExpanded: true,
                      dropdownColor: SakarColors.slateElevated,
                      iconEnabledColor: SakarColors.textSecondary,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: SakarColors.textPrimary,
                      ),
                      items: allTargets
                          .map(
                            (lang) => DropdownMenuItem(
                              value: lang,
                              child: Text(lang.burmeseName),
                            ),
                          )
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setState(() => _targetLang = v);
                      },
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // 3. Hero Scan Card (Camera / Gallery cleanly unified)
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: SakarColors.slateSurface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: SakarColors.hairlineDark),
            ),
            child: Column(
              children: [
                if (_imagePath != null) ...[
                  ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: Image.file(
                      File(_imagePath!),
                      height: 170,
                      width: double.infinity,
                      fit: BoxFit.cover,
                    ),
                  ),
                  const SizedBox(height: 14),
                ] else ...[
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: SakarColors.jadeGlow.withValues(alpha: 0.14),
                      border: Border.all(
                        color: SakarColors.jadeGlow.withValues(alpha: 0.4),
                      ),
                    ),
                    child: const Icon(
                      Icons.document_scanner_outlined,
                      color: SakarColors.jadeGlow,
                      size: 24,
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'ဓာတ်ပုံရိုက်ပြီး ချက်ချင်း ဘာသာပြန်ပါ',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: SakarColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'အလုပ်ရှင်စာရွက်၊ ဆေးရုံစာ၊ Menu နှင့် ဆိုင်းဘုတ်များ',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12,
                      color: SakarColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: SakarColors.sakarJade,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 13),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(13),
                          ),
                          textStyle: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        onPressed: _isProcessing
                            ? null
                            : () => _pickAndScan(ImageSource.camera),
                        icon: const Icon(Icons.camera_alt_outlined, size: 19),
                        label: const Text('ကင်မရာ'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: SakarColors.textPrimary,
                          backgroundColor: SakarColors.slateElevated,
                          side:
                              const BorderSide(color: SakarColors.hairlineDark),
                          padding: const EdgeInsets.symmetric(vertical: 13),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(13),
                          ),
                          textStyle: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        onPressed: _isProcessing
                            ? null
                            : () => _pickAndScan(ImageSource.gallery),
                        icon: const Icon(Icons.photo_library_outlined, size: 19),
                        label: const Text('ဓာတ်ပုံရွေး'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          if (_isProcessing) ...[
            const SizedBox(height: 12),
            const LinearProgressIndicator(
              minHeight: 2,
              color: SakarColors.jadeGlow,
              backgroundColor: SakarColors.slateElevated,
            ),
          ],

          if (_error != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: SakarColors.recordingCoral.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: SakarColors.recordingCoral.withValues(alpha: 0.45),
                ),
              ),
              child: Text(
                _error!,
                style: const TextStyle(
                  color: SakarColors.textPrimary,
                  fontSize: 13,
                ),
              ),
            ),
          ],

          const SizedBox(height: 14),

          // 4. Clean Extracted Text Card
          Container(
            padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
            decoration: BoxDecoration(
              color: SakarColors.slateSurface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: SakarColors.hairlineDark),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Text(
                      'ဖတ်ယူရရှိသော စာသား',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: SakarColors.textSecondary,
                      ),
                    ),
                    const Spacer(),
                    TextButton.icon(
                      onPressed: _isProcessing ? null : _translateCurrentText,
                      icon: const Icon(
                        Icons.translate_rounded,
                        size: 16,
                        color: SakarColors.jadeGlow,
                      ),
                      label: const Text(
                        'ဘာသာပြန်',
                        style: TextStyle(
                          fontSize: 12,
                          color: SakarColors.jadeGlow,
                        ),
                      ),
                    ),
                  ],
                ),
                TextField(
                  controller: _sourceController,
                  maxLines: 3,
                  style: const TextStyle(
                    fontSize: 14,
                    height: 1.5,
                    color: SakarColors.textPrimary,
                  ),
                  decoration: const InputDecoration(
                    hintText: 'ဓာတ်ပုံမှ ဖတ်ယူရရှိသော စာသား ဒီမှာ ပေါ်ပါမည်…',
                    hintStyle: TextStyle(
                      fontSize: 13,
                      color: SakarColors.textMuted,
                    ),
                    border: InputBorder.none,
                    isDense: true,
                    contentPadding: EdgeInsets.only(top: 4),
                  ),
                ),
              ],
            ),
          ),

          if (_translatedText.isNotEmpty) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: SakarColors.slateSurface,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: SakarColors.jadeGlow.withValues(alpha: 0.4),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        _targetLang.burmeseName,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: SakarColors.jadeGlow,
                        ),
                      ),
                      if (_fromCache) ...[
                        const SizedBox(width: 8),
                        const Text(
                          '· Cached',
                          style: TextStyle(
                            fontSize: 11,
                            color: SakarColors.textSecondary,
                          ),
                        ),
                      ],
                      const Spacer(),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        tooltip: 'AI ရှင်းပြပေးပါ',
                        icon: const Icon(
                          Icons.auto_awesome_outlined,
                          size: 19,
                          color: SakarColors.jadeGlow,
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
                        visualDensity: VisualDensity.compact,
                        tooltip: 'ကူးယူမယ်',
                        icon: const Icon(
                          Icons.copy_rounded,
                          size: 18,
                          color: SakarColors.textSecondary,
                        ),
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
                          visualDensity: VisualDensity.compact,
                          tooltip: 'အသံဖွင့်မယ်',
                          icon: const Icon(
                            Icons.volume_up_outlined,
                            size: 19,
                            color: SakarColors.textSecondary,
                          ),
                          onPressed: () {
                            ref.read(translatorControllerProvider.notifier)
                                .speakPhrase(_translatedText, _targetLang);
                          },
                        ),
                    ],
                  ),
                  const Divider(height: 12),
                  SelectableText(
                    _translatedText,
                    style: const TextStyle(
                      fontSize: 18,
                      height: 1.55,
                      fontWeight: FontWeight.w500,
                      color: SakarColors.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
