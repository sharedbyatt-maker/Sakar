#!/usr/bin/env python3
"""Stage verified Sakar Offline AI build assets from our self-hosted Cloudflare R2 bucket.

Zero dependency on third-party repos (eimg/mboard, PyPI, or HuggingFace) during CI builds.
Uses Python 3 stdlib only. Verifies exact byte size and SHA-256 hashes.
Downloads are skipped when existing files match expected size/hash.
"""
from __future__ import annotations

import hashlib
import urllib.request
from pathlib import Path

ANDROID_MAIN = Path(__file__).resolve().parents[1] / "app" / "src" / "main"
R2_BUILD_BASE = "https://pub-2140f4ecfc92495e9e88bfb91bfff53e.r2.dev/build-v1"

# (relative path under src/main, expected byte size, expected sha256 or None)
R2_FILES: list[tuple[str, int, str | None]] = [
    ("assets/speech/speech.ort", 17_073_528, None),
    ("assets/speech/silero_vad_16k_op15.onnx", 1_250_932, None),
    ("assets/speech/vocab.json", 60_989, None),
    ("assets/nara/android.html", 298, None),
    ("assets/nara/frontend.js", 12_725, None),
    (
        "assets/nara/pack/english.js",
        2_948_197,
        "73bb6ebd49e6d880fba7187b4d38f2423437516f75652c2d69bbae867cfe81f3",
    ),
    (
        "assets/nara-native/rules.js",
        34_969,
        "964207d70669c167fc61fb4e9184e6f1d35338d091a5ba7287b2e9a8ca7e8c58",
    ),
    ("assets/voices/catalog.json", 3_184, None),
    ("jniLibs/arm64-v8a/libmbtranslate.so", 888_440, None),
    ("jniLibs/x86_64/libmbtranslate.so", 894_552, None),
]


def sha256_file(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as f:
        for chunk in iter(lambda: f.read(1024 * 1024), b""):
            h.update(chunk)
    return h.hexdigest()


def download(url: str, dest: Path, expected_size: int, expected_sha: str | None) -> None:
    dest.parent.mkdir(parents=True, exist_ok=True)
    if dest.is_file() and dest.stat().st_size == expected_size:
        if expected_sha is None or sha256_file(dest) == expected_sha:
            print(f"OK (cached): {dest.relative_to(ANDROID_MAIN)}")
            return

    print(f"Downloading: {url}")
    tmp = dest.with_suffix(dest.suffix + ".part")
    req = urllib.request.Request(url, headers={"User-Agent": "Sakar-Build/1.0"})
    with urllib.request.urlopen(req, timeout=120) as resp, tmp.open("wb") as out:
        while True:
            chunk = resp.read(256 * 1024)
            if not chunk:
                break
            out.write(chunk)

    actual_size = tmp.stat().st_size
    if actual_size != expected_size:
        tmp.unlink(missing_ok=True)
        raise RuntimeError(
            f"Size mismatch for {dest.name}: expected {expected_size}, got {actual_size}"
        )
    if expected_sha is not None:
        actual_sha = sha256_file(tmp)
        if actual_sha != expected_sha:
            tmp.unlink(missing_ok=True)
            raise RuntimeError(
                f"SHA-256 mismatch for {dest.name}: expected {expected_sha}, got {actual_sha}"
            )
    tmp.replace(dest)
    print(f"Ready: {dest.relative_to(ANDROID_MAIN)} ({actual_size:,} bytes)")


def main() -> None:
    print(f"Staging Sakar Offline AI assets from R2 into: {ANDROID_MAIN}")
    for rel, size, sha in R2_FILES:
        download(f"{R2_BUILD_BASE}/{rel}", ANDROID_MAIN / rel, size, sha)
    print("All Offline AI assets staged and verified successfully from Cloudflare R2!")


if __name__ == "__main__":
    main()
