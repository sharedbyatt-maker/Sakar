import 'package:flutter_test/flutter_test.dart';
import 'package:sakar/core/languages.dart';
import 'package:sakar/services/ocr_service.dart';

void main() {
  group('AppLanguages & OcrService', () {
    test('byApiCode resolves all supported languages and falls back to English', () {
      expect(AppLanguages.byApiCode('my'), AppLanguages.myanmar);
      expect(AppLanguages.byApiCode('en'), AppLanguages.english);
      expect(AppLanguages.byApiCode('th'), AppLanguages.thai);
      expect(AppLanguages.byApiCode('ja'), AppLanguages.japanese);
      expect(AppLanguages.byApiCode('zh-Hans'), AppLanguages.chinese);
      expect(AppLanguages.byApiCode('unknown'), AppLanguages.english);
    });

    test('OcrService routes Auto, Thai, and Myanmar to cloud vision and EN/JP/CN to on-device ML Kit', () {
      expect(OcrService.usesCloudVisionCode(null), isTrue);
      expect(OcrService.usesCloudVisionCode('auto'), isTrue);
      expect(OcrService.usesCloudVisionCode('th'), isTrue);
      expect(OcrService.usesCloudVisionCode('en'), isFalse);
      expect(OcrService.usesCloudVision(AppLanguages.thai), isTrue);
      expect(OcrService.usesCloudVision(AppLanguages.myanmar), isTrue);
      expect(OcrService.usesCloudVision(AppLanguages.english), isFalse);
      expect(OcrService.usesCloudVision(AppLanguages.japanese), isFalse);
      expect(OcrService.usesCloudVision(AppLanguages.chinese), isFalse);
    });
  });
}
