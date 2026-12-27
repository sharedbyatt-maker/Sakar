# Sakar release checks

## Candidate

The PR workflow builds an Android debug APK with test ads and no production token. Use it for offline testing. The build does not authorize cloud translation. The Android application ID matches production, so use a separate test device or profile to avoid a signing conflict or loss of local history.

## Worker before client

- Deploy the Worker with the existing KV binding and the new SQLite-backed MonthlyQuota Durable Object migration. Confirm the target account, route, model configuration and migration history before deployment.
- The initial UTC monthly budgets are 1,900,000 translation input characters, 1,000 Vision requests and 3,000 explanations across all users. Adjust to the actual provider budget. They count reservations, including failures. They do not measure monetary cost, model tokens, retries or output length. The per-IP checks remain isolate-local.
- Confirm secrets via the provider's secret manager. The previous client contained a nonempty default token. Rotate any active value in coordination with the client rollout. Mobile tokens cannot provide individual identity.
- Verify a staging request, a cache hit, a contextual miss, medical privacy, exhausted budget and provider failure. Missing quota binding disables uncached inference. The new v6 cache ignores prior entries. Avoid rolling back the migration or deleting usage data.

## Device and language QA

- Run the existing tests and inspect the PR artifacts. The generated my-th-review CSV contains 900 combinations from 30 templates and 90 nouns. These are unreviewed draft references. Record actual online and offline results and fluent human review in copies of the CSV. Run python3 app/tool/benchmark.py results.csv for coverage and exact matches. Exact matches do not measure semantic quality.
- Check independent real speech samples in both directions, including numbers, names, prices, Thai question particles, pronunciation, medical negations and units. Verify Japanese text containing only Han characters with manual language selection.
- Test on 3 and 4 GB RAM Android devices. Record model download interruption, recovery, disk usage, low-memory behavior, startup, peak RAM, battery and speech latency. Stop and restart during inference and playback. Verify PDF line breaks and Burmese glyph rendering, TXT and sharing, and inspect the offline network trace. Offline/private modes block cloud translation and system speech, so foreign voice input and output are limited. Ads and downloads may use the network.
- Private mode lasts for the current session and requires the Android base pack. No new translation history, transcript export or shared cache. Dictionary entries persist locally. Manually copied text and user exports leave the app. Check error counts in Settings. Local counters do not cover native crashes or replace production monitoring.
- Confirm redistribution permissions and notices for models, voices, fonts and native libraries. Check privacy disclosures, ad consent, ad account IDs and store data declarations against the actual deployed build.

## Signing and rollout

If the signing step reports invalid Base64, use the original upload keystore matching the app's Play certificate. On Windows, run this from the folder containing that file. Adjust the filename as needed.

```powershell
[Convert]::ToBase64String([IO.File]::ReadAllBytes((Resolve-Path '.\upload-keystore.jks').Path)) | Set-Clipboard
```

Paste directly into the repository Actions secret ANDROID_KEYSTORE_BASE64. Clear the clipboard after updating it. Do not paste the password, a path, a certificate, or the contents of key.properties into that field. Re-run the failed signing workflow after saving the secret.

- Keep APP_API_TOKEN, ANDROID_KEYSTORE_BASE64, ANDROID_KEYSTORE_PASSWORD, ANDROID_KEY_PASSWORD and ANDROID_KEY_ALIAS in Actions secrets only. Verify the signing fingerprint against the Play upload certificate. Confirm the workflow run number exceeds the last published version code.
- The release workflow requires valid signing credentials. Use the PR debug workflow for offline testing without signing secrets. Only the signed release AAB is a Play candidate. Verify the workflow signature check and checksum. Test production ad configuration using registered test devices.
- Internal testing first, followed by closed testing after review. Record device, version, reviewer, failures and fixes. Promote only after review of crashes, ANRs, quota usage and translations. Halt a problematic rollout and publish a corrected bundle with a higher version code. iOS builds and native offline parity need independent validation.
