# Live interpreter verification

Test Myanmar both ways with English, Thai, Japanese and Simplified Chinese. Report each direction and mode separately.

## Automated checks

- In backend run `node --test test/*.test.mjs` and `npm run typecheck`.
- In app run `flutter analyze --no-fatal-infos` and `flutter test`.
- The live matrix drives the real controller and API with simulated audio, time, provider replies, storage faults and local model output. Eight sessions each alternate 100 turns over 30 simulated minutes. The tests cover silence, busy, interrupted final, lost final, playback errors, late and duplicate callbacks, stop, turn history and offline isolation.
- Run `python3 tool/benchmark.py --live > live-review.csv` in app or use the live-review CI artifact. Each direction has 50 source prompts repeated online and offline. Generated references need bilingual review. The output columns start blank.

## Review files and measurement

Run these commands from the app directory.

```sh
python3 tool/voice_qa.py > phrase-review.csv
python3 tool/benchmark.py --live > live-review.csv
python3 tool/voice_qa.py live-review.csv > summary.csv
```

The first command checks all 4,500 expanded texts for placeholders, duplicates and expected scripts. Use the five review columns to record bilingual feedback. Preserve all rows and the first five columns of live-review.csv. Use one file per device and build. Enter yes or no in audio_ok, cutoff and review (meaning preserved), leaving untested fields blank. Enter whole milliseconds in end_to_audio_ms and actual ASR and translation text. Summaries include denominators and nearest-rank p50 and p95. Empty latency fields mean no timings.

The live provider chain has a target of 6.8 seconds inside the app's eight-second HTTP timeout. Check provider outcome logs without recording utterances. Review timeout rates separately by direction. Compare end-of-speech latency on hardware. The HTTP timeout excludes recognition, local fallback and playback.

## Device verification still required

Use a physical Android 12+ phone with an installed on-device recognizer and downloaded offline voices for each target. Check Android 11 or a missing speech pack for a clear failure without network fallback. Install the Burmese translation and Nara voice packs and the matching ML Kit packs before airplane mode. Thai, Japanese and Chinese offline translations pass through English.

1. Run the same prompts on baseline and candidate. Include names, prices, dates, times, negation, polite forms and short repeated numbers. Transcribe what was actually spoken. Have bilingual reviewers flag omissions, invented details, changed meaning and pronunciation problems.
2. Alternate speakers for 100 turns over 30 real minutes. Pause mid-sentence for 0.5, 1.5 and 2.5 seconds. Try 20, 45 and 85 seconds of speech. Check text at chunk boundaries, echo, missing first words and duplicate audio. Record p50 and p95 from end of speech to first audible output, cold and warm.
3. Repeat on speaker and Bluetooth, with background noise, low RAM, interrupted audio focus, permission denial, app backgrounding, repeated Stop and language changes. Confirm the microphone closes after Stop and playback never reopens a stopped session.
4. Disable connectivity during recognition and translation. Restore it between turns. Verify no stale result replaces newer text. In strict offline and private mode verify speech and translation make no remote requests. Check private history remains empty. Use synthetic data.
5. Record OS, engine, locale, pack versions, memory, failures and recovery by direction. Block release on privacy leaks, crashes, wrong-speaker output or unreviewed critical meaning changes. Verify release APK and signed AAB against the expected certificate separately.

No device measurements or release signature results are implied by CI.
