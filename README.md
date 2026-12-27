> Release candidate work is tracked in [RELEASE.md](RELEASE.md). Online providers have quotas and may incur charges. Offline translation packs require Android. The PR debug APK uses test ads and no API token.

# Sakar (စကား) — Myanmar Real-Time Live Voice & Camera Translator (Android + iOS)

Sakar translates live conversations between Myanmar and English, Thai, Japanese or Simplified Chinese. See the [device test plan](VOICE_QA.md) for coverage and verification steps.

## Offline voice on Android

- Install the base translation pack and a Burmese Nara voice. Freococo handles Burmese speech input. Thai, Japanese and Chinese translation also needs the corresponding ML Kit packs and uses English as an intermediate language.
- Foreign speech input in offline or private mode needs Android 12 or later, an on-device recognizer and an installed locale. Android 8–11 can still use offline text and the bundled Burmese recognizer. Speech playback requires a local voice.
- The app checks numbers and supported units after translation, including intermediate English when present. If it cannot confirm a value, it may ask for a repeat. Verify important amounts and dates against the original.

## Key Features
- **Ping-Pong `LIVE` Interpreter Mode**: One-tap hands-free alternating conversation (`MY ⇄ Foreign`) with automatic mic switching, speech completion with a length-based timeout, and session cancellation.
- **Live Chat Transcript + 180° Split View**: Switch between face-to-face 180° flip panels and a scrollable chat-style transcript with one-tap audio replay.
- **Smart Context Modes**: `💬 Daily` | `🏥 Medical` | `💼 Work` — adapts translation tone and terminology to the situation.
- **Pronunciation Guide**: Shows Burmese phonetic spelling + romanization under foreign translations so users can speak naturally.
- **Bidirectional & Auto-Detect Paste**: Translate pasted messages up to 2,000 characters with `MY→XX`, `XX→MY`, or `AUTO→MY`.
- **Camera / Photo OCR**:
  - **Thai (`TH`) & Myanmar (`MY`)**: Gemini Vision (`/v1/ocr-translate`)
  - **English (`EN`), Japanese (`JP`), Chinese (`CN`)**: Offline on-device Google ML Kit OCR
- **Phrasebook & History**: Offline phrasebook with instant search, plus SQLite history with ⭐ Favorites filter, Copy, TTS, and Delete.

## Architecture
- Speech recognition uses Freococo for Burmese when selected, OS recognition for online use and the on-device recognizer for supported offline languages.
- **Translation (Provider Chain)**:
  - **Primary**: Google AI Studio **Gemini** (`gemini-3.5-flash-lite`, configurable via `GEMINI_MODEL`).
  - **Automatic Fallback**: Cloudflare Workers AI **`@cf/aisingapore/gemma-sea-lion-v4-27b-it`** → **`@cf/meta/m2m100-1.2b`** (plus optional Azure Translator override if `AZURE_TRANSLATOR_KEY` is set).
- **Multi-Layer Smart Cache**:
  - **L1**: Flutter in-memory LRU (100 entries) + in-flight request deduplication
  - **L2**: Local SQLite LRU (2,000 entries)
  - **L3**: Cloudflare Edge Cache (`caches.default`, 0 KV reads/writes)
  - **L4**: Cloudflare KV (`TRANSLATE_CACHE`, 90-day TTL for primary / 7-day TTL for fallback, max 1 KV write per unique cache miss)
- **Abuse Protection**: Constant-time `X-App-Token` verification, isolate-local in-memory per-IP rate limiting & daily character budget (0 KV writes), and payload size guards.

## Quick Start

### 1. Deploy Cloudflare Worker Backend (`backend/`)
Connected via Cloudflare Workers Builds (auto-deploys on push to `main`) or manually:
```bash
cd backend
npm install
npm run typecheck
npx wrangler deploy
```
Configure Secrets in Cloudflare Worker → **Settings → Variables and Secrets**:
- `GEMINI_API_KEY` (Secret) — Google AI Studio API key
- `APP_API_TOKEN` (Secret) — strong random token shared with the Flutter app

### 2. Build & Test Flutter App (`app/`)
```bash
cd app
flutter pub get
flutter analyze --no-fatal-infos
flutter test
flutter build apk --release \
  --dart-define=WORKER_BASE_URL=https://sakar-api.sharedbyatt.workers.dev \
  --dart-define=APP_API_TOKEN=YOUR_TOKEN \
  --dart-define=USE_TEST_ADS=true
```

## License
MIT
