import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import '../core/languages.dart';

/// On-device OCR service powered by Google ML Kit Text Recognition.
/// Supports English (Latin), Japanese, and Chinese scripts offline.
class OcrService {
  static const List<AppLanguage> supportedSourceLanguages = [
    AppLanguages.english,
    AppLanguages.japanese,
    AppLanguages.chinese,
  ];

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
