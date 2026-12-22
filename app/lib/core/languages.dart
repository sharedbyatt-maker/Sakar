/// Supported languages for MY <-> EN / TH / JP / CN live translation.
class AppLanguage {
  final String apiCode;
  final String asrLocale;
  final String ttsLocale;
  final String shortCode;
  final String nativeName;
  final String burmeseName;
  final String flag;
  final bool supportsNativeTts;

  const AppLanguage({
    required this.apiCode,
    required this.asrLocale,
    required this.ttsLocale,
    required this.shortCode,
    required this.nativeName,
    required this.burmeseName,
    required this.flag,
    required this.supportsNativeTts,
  });
}

class AppLanguages {
  static const myanmar = AppLanguage(
    apiCode: 'my',
    asrLocale: 'my_MM',
    ttsLocale: 'my-MM',
    shortCode: 'MY',
    nativeName: 'မြန်မာ',
    burmeseName: 'မြန်မာ',
    flag: '🇲🇲',
    // Option A: Burmese output uses crisp large subtitles rather than OS TTS.
    supportsNativeTts: false,
  );

  static const english = AppLanguage(
    apiCode: 'en',
    asrLocale: 'en_US',
    ttsLocale: 'en-US',
    shortCode: 'EN',
    nativeName: 'English',
    burmeseName: 'အင်္ဂလိပ်',
    flag: '🇺🇸',
    supportsNativeTts: true,
  );

  static const thai = AppLanguage(
    apiCode: 'th',
    asrLocale: 'th_TH',
    ttsLocale: 'th-TH',
    shortCode: 'TH',
    nativeName: 'ไทย',
    burmeseName: 'ထိုင်း',
    flag: '🇹🇭',
    supportsNativeTts: true,
  );

  static const japanese = AppLanguage(
    apiCode: 'ja',
    asrLocale: 'ja_JP',
    ttsLocale: 'ja-JP',
    shortCode: 'JP',
    nativeName: '日本語',
    burmeseName: 'ဂျပန်',
    flag: '🇯🇵',
    supportsNativeTts: true,
  );

  static const chinese = AppLanguage(
    apiCode: 'zh-Hans',
    asrLocale: 'zh_CN',
    ttsLocale: 'zh-CN',
    shortCode: 'CN',
    nativeName: '中文',
    burmeseName: 'တရုတ်',
    flag: '🇨🇳',
    supportsNativeTts: true,
  );

  static const List<AppLanguage> foreignLanguages = [
    english,
    thai,
    japanese,
    chinese,
  ];

  static AppLanguage byApiCode(String code) {
    if (code == myanmar.apiCode) return myanmar;
    return foreignLanguages.firstWhere(
      (lang) => lang.apiCode == code,
      orElse: () => english,
    );
  }
}
