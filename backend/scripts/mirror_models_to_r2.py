#!/usr/bin/env python3
"""One-time mirror script: upload all verified Sakar Offline AI assets to Cloudflare R2.

Mirrors 16 files into bucket `sakar-models`:
- 10 build-time assets -> build-v1/<relative_path>
- 4 Nara Burmese voice packs -> voices-v1/<filename>
- 2 Offline Translator model files -> translation-v1/<filename>

Uses Python 3 stdlib + `npx wrangler r2 object put ... --remote`.
Usage:
  python backend/scripts/mirror_models_to_r2.py [--force]
"""
from __future__ import annotations

import hashlib
import os
import subprocess
import sys
import tempfile
import urllib.error
import urllib.request
from pathlib import Path

BUCKET = "sakar-models"
R2_PUBLIC_URL = "https://pub-2140f4ecfc92495e9e88bfb91bfff53e.r2.dev"
REPO_ROOT = Path(__file__).resolve().parents[2]
BACKEND_DIR = REPO_ROOT / "backend"
ANDROID_MAIN = REPO_ROOT / "app" / "android" / "app" / "src" / "main"
PREPARE_SCRIPT = REPO_ROOT / "app" / "android" / "scripts" / "prepare_offline_ai.py"
CACHE_DIR = Path(tempfile.gettempdir()) / "sakar-r2-mirror-cache"

MBOARD_RELEASES = "https://github.com/eimg/mboard/releases/download"

# (relative path under android/app/src/main, expected size or None, expected sha256 or None)
BUILD_ASSETS: list[tuple[str, int | None, str | None]] = [
    ("assets/speech/speech.ort", 17_073_528, None),
    ("assets/speech/silero_vad_16k_op15.onnx", 1_250_932, None),
    ("assets/speech/vocab.json", 60_989, None),
    ("assets/nara/android.html", 298, None),
    ("assets/nara/frontend.js", 12_725, None),
    (
        "assets/nara/pack/english.js",
        None,
        "73bb6ebd49e6d880fba7187b4d38f2423437516f75652c2d69bbae867cfe81f3",
    ),
    (
        "assets/nara-native/rules.js",
        None,
        "964207d70669c167fc61fb4e9184e6f1d35338d091a5ba7287b2e9a8ca7e8c58",
    ),
    ("assets/voices/catalog.json", 3_184, None),
    ("jniLibs/arm64-v8a/libmbtranslate.so", 888_440, None),
    ("jniLibs/x86_64/libmbtranslate.so", 894_552, None),
]

# (r2_key, source_url, expected_bytes, expected_sha256)
REMOTE_ASSETS: list[tuple[str, str, int, str]] = [
    (
        "voices-v1/nara-htet-myat-mixed.zip",
        f"{MBOARD_RELEASES}/voices-v1/nara-htet-myat-mixed.zip",
        58_356_719,
        "fbcdfd1d95297b11e2f8ffc7ed95267a384d83d12c706a3f9bed23d33e08ee77",
    ),
    (
        "voices-v1/nara-shoon-mixed.zip",
        f"{MBOARD_RELEASES}/voices-v1/nara-shoon-mixed.zip",
        58_351_215,
        "ff9a798f0d1e060026ec1376ad6bd09ab29c4fb42cfb5863ee2505702c788489",
    ),
    (
        "voices-v1/nara-thazin-mixed.zip",
        f"{MBOARD_RELEASES}/voices-v1/nara-thazin-mixed.zip",
        58_356_626,
        "6fe5f940c3ba37a03119a4791f03293e8abbcc62cdb5be6bccab674e3c12e1fd",
    ),
    (
        "voices-v1/nara-ko-banyar-mixed.zip",
        f"{MBOARD_RELEASES}/voices-v1/nara-ko-banyar-mixed.zip",
        58_355_127,
        "434b26a7546906a2d9937bb337089f4a64d073c817a5446fc388176200fb42f2",
    ),
    (
        "translation-v1/tokenizer.model",
        f"{MBOARD_RELEASES}/translation-v1/tokenizer.model",
        2_210_735,
        "abb0486c9edaaf32ee5b10074db0077263407d1fe4006c74ad2c6261285b6403",
    ),
    (
        "translation-v1/model.q10",
        f"{MBOARD_RELEASES}/translation-v1/model.q10",
        263_849_316,
        "0fb4ac32c2680bc08840cc84836e59ef2035a5e0713dcbe1f32bf189250e4952",
    ),
]


def sha256_file(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as f:
        for chunk in iter(lambda: f.read(1024 * 1024), b""):
            h.update(chunk)
    return h.hexdigest()


def head_check(r2_key: str) -> tuple[int, int]:
    url = f"{R2_PUBLIC_URL}/{r2_key}"
    req = urllib.request.Request(
        url, method="HEAD", headers={"User-Agent": "Sakar-R2-Mirror/1.0"}
    )
    try:
        with urllib.request.urlopen(req, timeout=20) as resp:
            length = int(resp.headers.get("Content-Length") or -1)
            return resp.status, length
    except urllib.error.HTTPError as e:
        return e.code, -1
    except Exception:
        return 0, -1


def download_verified(url: str, dest: Path, expected_size: int, expected_sha: str) -> None:
    dest.parent.mkdir(parents=True, exist_ok=True)
    if dest.is_file() and dest.stat().st_size == expected_size:
        if sha256_file(dest) == expected_sha:
            print(f"  OK (local cache verified): {dest.name}", flush=True)
            return
        dest.unlink(missing_ok=True)

    print(f"  Downloading: {url}", flush=True)
    tmp = dest.with_suffix(dest.suffix + ".part")
    req = urllib.request.Request(url, headers={"User-Agent": "Sakar-R2-Mirror/1.0"})
    with urllib.request.urlopen(req, timeout=300) as resp, tmp.open("wb") as out:
        while True:
            chunk = resp.read(512 * 1024)
            if not chunk:
                break
            out.write(chunk)

    actual_size = tmp.stat().st_size
    if actual_size != expected_size:
        tmp.unlink(missing_ok=True)
        raise RuntimeError(
            f"Size mismatch for {dest.name}: expected {expected_size}, got {actual_size}"
        )
    actual_sha = sha256_file(tmp)
    if actual_sha != expected_sha:
        tmp.unlink(missing_ok=True)
        raise RuntimeError(
            f"SHA-256 mismatch for {dest.name}: expected {expected_sha}, got {actual_sha}"
        )
    tmp.replace(dest)
    print(f"  Downloaded & verified: {dest.name} ({actual_size:,} bytes)", flush=True)


def upload_to_r2(r2_key: str, local_path: Path) -> None:
    npx = "npx.cmd" if os.name == "nt" else "npx"
    cmd = [
        npx,
        "wrangler",
        "r2",
        "object",
        "put",
        f"{BUCKET}/{r2_key}",
        f"--file={local_path}",
        "--remote",
    ]
    print(f"  Uploading -> r2://{BUCKET}/{r2_key} ({local_path.stat().st_size:,} bytes)...", flush=True)
    res = subprocess.run(cmd, cwd=str(BACKEND_DIR), check=False)
    if res.returncode != 0:
        raise RuntimeError(f"wrangler r2 object put failed for {r2_key} (exit {res.returncode})")


def ensure_build_assets() -> None:
    missing = [rel for rel, _, _ in BUILD_ASSETS if not (ANDROID_MAIN / rel).is_file()]
    if missing:
        print(f"Staging missing local build assets via {PREPARE_SCRIPT.name}...", flush=True)
        subprocess.run([sys.executable, str(PREPARE_SCRIPT)], check=True)


def main() -> None:
    force = "--force" in sys.argv[1:]
    ensure_build_assets()

    items: list[tuple[str, Path, int]] = []

    # 1. Verify local build assets
    print("\n=== Phase 1: Build Assets (10 files) ===", flush=True)
    for rel, expected_size, expected_sha in BUILD_ASSETS:
        local = ANDROID_MAIN / rel
        if not local.is_file():
            raise RuntimeError(f"Missing build asset: {local}")
        size = local.stat().st_size
        if expected_size is not None and size != expected_size:
            raise RuntimeError(f"Size mismatch for {rel}: expected {expected_size}, got {size}")
        if expected_sha is not None:
            actual_sha = sha256_file(local)
            if actual_sha != expected_sha:
                raise RuntimeError(
                    f"SHA-256 mismatch for {rel}: expected {expected_sha}, got {actual_sha}"
                )
        r2_key = f"build-v1/{rel}"
        items.append((r2_key, local, size))

    # 2. Download & verify remote voice + translator packs
    print("\n=== Phase 2: Remote Voice & Translator Packs (6 files) ===", flush=True)
    for r2_key, url, expected_size, expected_sha in REMOTE_ASSETS:
        local = CACHE_DIR / r2_key
        status, length = (0, -1) if force else head_check(r2_key)
        if not force and status == 200 and length == expected_size:
            print(f"  SKIP download (already verified on R2): {r2_key}", flush=True)
            items.append((r2_key, local, expected_size))
            continue
        download_verified(url, local, expected_size, expected_sha)
        items.append((r2_key, local, expected_size))

    # 3. Upload to Cloudflare R2
    print("\n=== Phase 3: Upload to Cloudflare R2 ===", flush=True)
    summary: list[tuple[str, int, str]] = []
    for r2_key, local, expected_size in items:
        status, length = (0, -1) if force else head_check(r2_key)
        if not force and status == 200 and length == expected_size:
            print(f"  SKIP upload (already on R2): {r2_key} ({expected_size:,} bytes)", flush=True)
            summary.append((r2_key, expected_size, "SKIPPED"))
            continue
        upload_to_r2(r2_key, local)
        summary.append((r2_key, expected_size, "UPLOADED"))

    # 4. Final public HTTP HEAD verification pass
    print("\n=== Phase 4: Public R2 HTTP HEAD Verification ===", flush=True)
    failures: list[str] = []
    total_bytes = 0
    for r2_key, _, expected_size in items:
        status, length = head_check(r2_key)
        total_bytes += expected_size
        ok = status == 200 and length == expected_size
        mark = "OK" if ok else "FAIL"
        print(
            f"  [{mark}] {r2_key} -> HTTP {status}, Content-Length={length:,} (expected {expected_size:,})",
            flush=True,
        )
        if not ok:
            failures.append(f"{r2_key}: HTTP {status}, len={length}, expected={expected_size}")

    print(f"\n=== Summary ({len(summary)} files, {total_bytes / (1024 * 1024):.1f} MiB total) ===")
    for key, size, state in summary:
        print(f"  {state:8s}  {size:12,d} B  {key}")

    if failures:
        print("\nFAILED verification for:", file=sys.stderr)
        for f in failures:
            print(f"  - {f}", file=sys.stderr)
        sys.exit(1)

    print(f"\nSUCCESS: All {len(items)} files verified live at {R2_PUBLIC_URL}/")


if __name__ == "__main__":
    main()
