#!/usr/bin/env python3
"""Stage verified offline AI assets (Freococo ASR, Silero VAD, Nara G2P, JNI translator).

Uses Python 3 stdlib only. Verifies SHA-256 hashes where pinned.
Downloads are skipped when existing files match expected size/hash.
"""
from __future__ import annotations

import hashlib
import importlib.util
import json
import re
import sys
import tempfile
import urllib.request
import zipfile
from pathlib import Path

ANDROID_MAIN = Path(__file__).resolve().parents[1] / "app" / "src" / "main"
MBOARD_REV = "e0ebd73ade57b87c9e0cc52dfd7023996954f7ea"
MBOARD_RAW = f"https://raw.githubusercontent.com/eimg/mboard/{MBOARD_REV}/android/app/src/main"
NARA_REPO_REV = "3bb67349a64aa700c48964687f02c69635d4eeb9"
NARA_RAW = f"https://huggingface.co/YeeNyunn/nara-mini-v1/resolve/{NARA_REPO_REV}"

CMUDICT_URL = (
    "https://files.pythonhosted.org/packages/27/5d/"
    "b14b1d8319c977771e8e94eb7f34404dd116f1d7d78dd9e0f2da87ac4609/"
    "cmudict-1.1.1-py3-none-any.whl"
)
CMUDICT_SHA256 = "4b4737c0fa52375b1601d7b63824f155879a824064b6ecac07d347eae60fc046"
EXPECTED_ENGLISH_JS_SHA256 = "73bb6ebd49e6d880fba7187b4d38f2423437516f75652c2d69bbae867cfe81f3"
EXPECTED_RULES_JS_SHA256 = "964207d70669c167fc61fb4e9184e6f1d35338d091a5ba7287b2e9a8ca7e8c58"

# (relative path under src/main, expected byte size or None)
MBOARD_FILES = [
    ("assets/speech/speech.ort", 17_073_528),
    ("assets/speech/silero_vad_16k_op15.onnx", 1_250_932),
    ("assets/speech/vocab.json", 60_989),
    ("assets/nara/android.html", 298),
    ("assets/nara/frontend.js", 12_725),
    ("assets/voices/catalog.json", 3_184),
    ("jniLibs/arm64-v8a/libmbtranslate.so", 888_440),
    ("jniLibs/x86_64/libmbtranslate.so", 894_552),
]

NARA_FRONTEND_FILES = [
    "frontend/__init__.py",
    "frontend/char_map.py",
    "frontend/g2p_my.py",
    "frontend/lexicon_exceptions.tsv",
    "frontend/mined_rules.tsv",
    "frontend/my_numbers.py",
]

IPA_MAP = dict(
    zip(
        "AA AE AH AO AW AY B CH D DH EH ER EY F G HH IH IY JH K L M N NG OW OY P R S SH T TH UH UW V W Y Z ZH".split(),
        "ɑː æ ʌ ɔː W I b ʧ d ð ɛ ɜːɹ A f ɡ h ɪ iː ʤ k l m n ŋ O Y p ɹ s ʃ t θ ʊ uː v w j z ʒ".split(),
    )
)
REDUCED = {"AH0": "ə", "ER0": "ɚ", "IY0": "i", "UW0": "u"}


def sha256_file(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as f:
        for chunk in iter(lambda: f.read(1024 * 1024), b""):
            h.update(chunk)
    return h.hexdigest()


def _label(path: Path) -> str:
    try:
        return str(path.relative_to(ANDROID_MAIN))
    except ValueError:
        return path.name


def download(url: str, dest: Path, expected_size: int | None = None) -> None:
    dest.parent.mkdir(parents=True, exist_ok=True)
    if dest.is_file() and (expected_size is None or dest.stat().st_size == expected_size):
        print(f"OK (cached): {_label(dest)}")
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
    if expected_size is not None and tmp.stat().st_size != expected_size:
        actual = tmp.stat().st_size
        tmp.unlink(missing_ok=True)
        raise RuntimeError(
            f"Size mismatch for {dest.name}: expected {expected_size}, got {actual}"
        )
    tmp.replace(dest)
    print(f"Ready: {_label(dest)} ({dest.stat().st_size:,} bytes)")


def build_english_js(dest: Path) -> None:
    dest.parent.mkdir(parents=True, exist_ok=True)
    if dest.is_file() and sha256_file(dest) == EXPECTED_ENGLISH_JS_SHA256:
        print(f"OK (verified): {dest.relative_to(ANDROID_MAIN)}")
        return

    with tempfile.TemporaryDirectory() as tmp_dir:
        whl_path = Path(tmp_dir) / "cmudict.whl"
        download(CMUDICT_URL, whl_path)
        actual_whl = sha256_file(whl_path)
        if actual_whl != CMUDICT_SHA256:
            raise RuntimeError(
                f"CMUdict SHA-256 mismatch: expected {CMUDICT_SHA256}, got {actual_whl}"
            )
        with zipfile.ZipFile(whl_path) as data:
            lines = data.read("cmudict/data/cmudict.dict").decode("utf-8").splitlines()

    words: dict[str, str] = {}
    for line in lines:
        word, *phones = line.partition("#")[0].split()
        if not re.fullmatch(r"[a-z]+(?:'[a-z]+)*", word):
            continue
        sounds: list[str] = []
        for phone in phones:
            stress = {"1": "ˈ", "2": "ˌ"}.get(phone[-1], "")
            sounds.append(stress + REDUCED.get(phone, IPA_MAP[phone.rstrip("012")]))
        words[word] = "".join(sounds)

    words.update(
        {
            "read": "ɹˈiːd",
            "mboard": "ˈɛm bˈɔːɹd",
            "iphone": "ˈI fˈOn",
            "android": "ˈændɹYd",
            "meeting": "mˈiːɾɪŋ",
            "keyboard": "kˈiːbɔːɹd",
            "world": "wˈɜːld",
            "wifi": "wˈIfˌI",
            "myanmar": "mjæn mˈɑːɹ",
            "chatgpt": "ʧˈæt ʤˈiː pˈiː tˈiː",
            "app": "ˈæp",
            "apps": "ˈæps",
            "online": "ˌɑːnlˈIn",
            "facebook": "fˈAsbʊk",
        }
    )
    table = "".join(f"{key}\t{words[key]}\n" for key in sorted(words))
    content = "const englishTable = " + json.dumps(table, ensure_ascii=False) + ";\n"
    dest.write_text(content, encoding="utf-8", newline="\n")

    actual_js = sha256_file(dest)
    if actual_js != EXPECTED_ENGLISH_JS_SHA256:
        raise RuntimeError(
            f"english.js SHA-256 mismatch: expected {EXPECTED_ENGLISH_JS_SHA256}, got {actual_js}"
        )
    print(f"Generated & verified: {dest.relative_to(ANDROID_MAIN)} ({len(words):,} words)")


def build_rules_js(dest: Path) -> None:
    dest.parent.mkdir(parents=True, exist_ok=True)
    if dest.is_file() and sha256_file(dest) == EXPECTED_RULES_JS_SHA256:
        print(f"OK (verified): {dest.relative_to(ANDROID_MAIN)}")
        return

    with tempfile.TemporaryDirectory() as tmp_dir:
        tmp_root = Path(tmp_dir)
        for rel in NARA_FRONTEND_FILES:
            out = tmp_root / rel
            download(f"{NARA_RAW}/{rel}", out)

        sys.path.insert(0, str(tmp_root))
        try:
            # Import fresh from temp_root
            from frontend import char_map, g2p_my as g, my_numbers  # type: ignore

            voicing, schwa = g.load_mined()
            rules = {
                name: getattr(g, name)
                for name in (
                    "INDEP_TO_A",
                    "ONSET",
                    "VELAR_PAL",
                    "ASPIRATE",
                    "V",
                    "VOICE_MAP",
                    "PUNCT",
                )
            }
            rules.update(
                final={c: g.final_class(c) for c in g.ONSET},
                closed={a + b: v for (a, b), v in g.RHYME_CLOSED.items()},
                lex=g.load_lexicon(),
                classifiers=sorted(g.CLASSIFIERS),
                voice=sorted(a + ":" + b for a, b in voicing),
                schwa=sorted(a + ":" + b for a, b in schwa),
                char=char_map.CHAR,
                rhyme=char_map.RHYME_SPLIT,
                digits=my_numbers.DIGITS,
                places=my_numbers.PLACES,
                creaky=my_numbers.CREAKY,
            )
            rules_json = json.dumps(rules, ensure_ascii=False)
            dest.write_text(
                "const phonemize = burmeseFrontend(" + rules_json + ");",
                encoding="utf-8",
                newline="\n",
            )
        finally:
            if str(tmp_root) in sys.path:
                sys.path.remove(str(tmp_root))

    actual = sha256_file(dest)
    if actual != EXPECTED_RULES_JS_SHA256:
        raise RuntimeError(
            f"rules.js SHA-256 mismatch: expected {EXPECTED_RULES_JS_SHA256}, got {actual}"
        )
    print(f"Generated & verified: {dest.relative_to(ANDROID_MAIN)} ({dest.stat().st_size:,} bytes)")


def main() -> None:
    print(f"Staging Sakar Offline AI assets into: {ANDROID_MAIN}")
    for rel, size in MBOARD_FILES:
        download(f"{MBOARD_RAW}/{rel}", ANDROID_MAIN / rel, size)

    build_english_js(ANDROID_MAIN / "assets/nara/pack/english.js")
    build_rules_js(ANDROID_MAIN / "assets/nara-native/rules.js")
    print("All Offline AI assets staged and verified successfully!")


if __name__ == "__main__":
    main()
