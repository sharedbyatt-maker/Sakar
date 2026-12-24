import 'package:flutter_test/flutter_test.dart';
import 'package:sakar/services/offline_ai_service.dart';

void main() {
  group('OfflineAiStatus & OfflineVoiceInfo', () {
    test('parses platform channel status map cleanly', () {
      final status = OfflineAiStatus.fromMap({
        'asrAvailable': true,
        'selectedVoice': 'htet-myat',
        'translatorReady': true,
        'translatorBytes': 266060051,
        'mlKitPacks': ['th', 'ja'],
        'voices': [
          {
            'id': 'htet-myat',
            'title': 'Htet Myat',
            'female': false,
            'bytes': 58356719,
            'installed': true,
            'selected': true,
          },
          {
            'id': 'shoon',
            'title': 'Shoon',
            'female': true,
            'bytes': 58351215,
            'installed': false,
            'selected': false,
          },
        ],
      });

      expect(status.asrAvailable, isTrue);
      expect(status.hasInstalledVoice, isTrue);
      expect(status.translatorReady, isTrue);
      expect(status.translatorSizeMb, closeTo(253.7, 0.2));
      expect(status.mlKitPacks, ['th', 'ja']);
      expect(status.voices.length, 2);
      expect(status.voices.first.sizeMb, closeTo(55.7, 0.2));
    });

    test('handles empty status safely', () {
      const status = OfflineAiStatus();
      expect(status.asrAvailable, isFalse);
      expect(status.hasInstalledVoice, isFalse);
      expect(status.translatorReady, isFalse);
      expect(status.mlKitPacks, isEmpty);
    });
  });
}
