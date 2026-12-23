import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import '../core/languages.dart';

/// On-device ML Kit OCR (EN/JP/CN) + Cloud Vision OCR routing (TH/MY).
class OcrService {
  static const List<AppLanguage> supportedSourceLanguages = [
    AppLanguages.thai,
    AppLanguages.english,
    AppLanguages.japanese,
    AppLanguages.chinese,
    AppLanguages.myanmar,
  ];

  /// Thai and Myanmar scripts use Gemini Vision OCR on the backend.
  static bool usesCloudVision(AppLanguage lang) =>
      lang.apiCode == 'th' || lang.apiCode == 'my';

  TextRecognitionScript _scriptFor(AppLanguage lang) {
    switch (lang.apiCode) {
      case 'ja':
        return TextRecognitionScript.japanese;
      case 'zh-Hans':
        return TextRecognitionScript.chinese;
      default:
        return TextRecognitionScript.latin;
    }
  }

  Future<String> recognizeFromPath(String imagePath, AppLanguage sourceLang) async {
    final recognizer = TextRecognizer(script: _scriptFor(sourceLang));
    try {
      final inputImage = InputImage.fromFilePath(imagePath);
      final recognized = await recognizer.processImage(inputImage);
      return recognized.text.trim();
    } finally {
      await recognizer.close();
    }
  }
}
