> Release candidate work is tracked in [RELEASE.md](RELEASE.md). Online providers have quotas and may incur charges. Offline translation packs require Android. The PR debug APK uses test ads and no API token.

# Sakar (စကား) — Myanmar Real-Time Live Voice & Camera Translator (Android + iOS)

Real-time **MY ⇄ EN / TH / JP / CN** live voice interpreter & camera OCR translator built for Android (including 3–4 GB RAM devices) and iOS, engineered for low API usage and **AdMob monetization**.

## Key Features
- **Ping-Pong `LIVE` Interpreter Mode**: One-tap hands-free alternating conversation (`MY ⇄ Foreign`) with automatic mic switching, TTS completion wait (12s safety timeout), and session cancellation.
- **Live Chat Transcript + 180° Split View**: Switch between face-to-face 180° flip panels and a scrollable chat-style transcript with one-tap audio replay.
- **Smart Context Modes**: `💬 Daily` | `🏥 Medical` | `💼 Work` — adapts translation tone and terminology to the situation.
- **Pronunciation Guide**: Shows Burmese phonetic spelling + romanization under foreign translations so users can speak naturally.
- **Bidirectional & Auto-Detect Paste**: Translate pasted messages up to 2,000 characters with `MY→XX`, `XX→MY`, or `AUTO→MY`.
- **Camera / Photo OCR**:
  - **Thai (`TH`) & Myanmar (`MY`)**: Gemini Vision (`/v1/ocr-translate`)
  - **English (`EN`), Japanese (`JP`), Chinese (`CN`)**: Offline on-device Google ML Kit OCR
- **Phrasebook & History**: Offline phrasebook with instant search, plus SQLite history with ⭐ Favorites filter, Copy, TTS, and Delete.

## Architecture
- **Speech-to-Text (ASR)**: OS built-in `SpeechRecognizer` (`speech_to_text`) — **\$0**.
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
