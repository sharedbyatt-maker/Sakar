# Sakar (စကား) — Myanmar Live Voice Translator (Android + iOS)

Real-time **MY ⇄ EN / TH / JP / CN** live voice & text translator built for low-RAM Android devices (3–4 GB RAM) and iOS, engineered for **\$0 API cost at launch** and **AdMob monetization**.

## Architecture
- **Speech-to-Text (ASR)**: OS built-in `SpeechRecognizer` (`speech_to_text`) — **\$0**, supports `my-MM`, `en-US`, `th-TH`, `ja-JP`, `zh-CN`.
- **Translation (MT)**: **Cloudflare Workers + KV 90-day Cache** → **Azure Translator F0** (2,000,000 chars/month free) + local SQLite LRU cache (500 phrases).
- **Text-to-Speech (TTS)**: Option A — OS built-in `TextToSpeech` (`flutter_tts`) — **\$0**, auto-speaks **EN / TH / JP / CN** (with `0.75x` slow replay); **MY** displays crisp, large adjustable subtitles (+ Copy & Fullscreen Show Card).
- **iOS Ready**: Includes `NSMicrophoneUsageDescription`, `NSSpeechRecognitionUsageDescription`, `AVAudioSession` speaker routing (`playAndRecord` + `defaultToSpeaker`), and platform-split AdMob IDs.

## Quick Start

### 1. Push to GitHub
```bash
cd Sakar
git init -b main
git add .
git commit -m "Initial MVP: Flutter Android+iOS app + Cloudflare Workers Azure F0 proxy"
git remote add origin https://github.com/sharedbyatt-maker/Sakar.git
git push -u origin main
```

### 2. Deploy Cloudflare Worker Backend (\$0)
```bash
cd backend
npm install
npx wrangler kv namespace create TRANSLATE_CACHE
# Paste the returned KV id into backend/wrangler.toml

npx wrangler secret put AZURE_TRANSLATOR_KEY
npx wrangler secret put AZURE_TRANSLATOR_REGION   # e.g. southeastasia
npx wrangler secret put APP_API_TOKEN             # generate any strong random string
npm run deploy
```

### 3. Configure & Run Flutter App (Android / iOS)
1. Open `app/lib/core/app_config.dart` and set:
   - `workerBaseUrl` (your deployed Cloudflare Worker URL)
   - `appApiToken` (matching `APP_API_TOKEN`)
   - Live AdMob Unit IDs (test IDs are enabled by default for debug builds)
2. Update your real AdMob App ID in:
   - `app/android/app/src/main/AndroidManifest.xml`
   - `app/ios/Runner/Info.plist`
3. Run:
```bash
cd app
flutter create . --platforms=android,ios   # generates Gradle/Xcode boilerplate while keeping lib/, assets/, manifests
flutter pub get
flutter test
flutter run
```

## License
MIT
