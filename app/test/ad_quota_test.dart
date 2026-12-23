import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sakar/core/app_config.dart';
import 'package:sakar/services/ad_service.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('AdService daily quotas', () {
    test('Vision OCR grants 3 free scans/day and +5 on rewarded bonus', () async {
      final ads = AdService();
      expect(await ads.remainingVisionOcrScans(), AppConfig.dailyFreeVisionOcr);

      await ads.consumeVisionOcrScan();
      await ads.consumeVisionOcrScan();
      await ads.consumeVisionOcrScan();
      expect(await ads.remainingVisionOcrScans(), 0);

      await ads.grantVisionOcrBonus();
      expect(await ads.remainingVisionOcrScans(), AppConfig.rewardedOcrBonusScans);
    });

    test('AI Understand grants 3 free uses/day and unlocks for 2 hours on reward', () async {
      final ads = AdService();
      expect(await ads.canUseUnderstand(), isTrue);
      expect(await ads.remainingUnderstandUses(), AppConfig.dailyFreeUnderstand);

      await ads.consumeUnderstandUse();
      await ads.consumeUnderstandUse();
      await ads.consumeUnderstandUse();
      expect(await ads.remainingUnderstandUses(), 0);
      expect(await ads.canUseUnderstand(), isFalse);

      await ads.grantUnderstandUnlock();
      expect(await ads.isUnderstandUnlocked(), isTrue);
      expect(await ads.canUseUnderstand(), isTrue);

      // Consuming while unlocked should not error or lock out the user.
      await ads.consumeUnderstandUse();
      expect(await ads.canUseUnderstand(), isTrue);
    });
  });
}
