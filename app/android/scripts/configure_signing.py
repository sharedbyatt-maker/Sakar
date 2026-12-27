"""Restore the existing upload key on an ephemeral release runner."""
import base64
import binascii
import os
from pathlib import Path
import subprocess
import sys


def decode_keystore(value):
    value = value.strip().lstrip("\ufeff").strip()
    value = value.removeprefix("ANDROID_KEYSTORE_BASE64=").strip()
    if len(value) > 1 and value[0] == value[-1] and value[0] in ("'", '"'):
        value = value[1:-1]
    if value.startswith("data:") and ";base64," in value:
        value = value.split(";base64,", 1)[1]
    lines = value.strip().splitlines()
    if lines and lines[0] == "-----BEGIN CERTIFICATE-----" and lines[-1] == "-----END CERTIFICATE-----":
        # Windows certutil uses this wrapper even for binary keystore files.
        lines = lines[1:-1]
    raw = "".join("".join(lines).replace("\\r", "").replace("\\n", "").split())
    raw = raw.replace("-", "+").replace("_", "/")
    if not raw:
        raise ValueError("empty")
    raw += "=" * (-len(raw) % 4)
    data = base64.b64decode(raw, validate=True)
    if base64.b64encode(data).decode("ascii") != raw:
        raise ValueError("non-canonical")
    return data


def property_value(value):
    # Java Properties.load(InputStream) uses ISO-8859-1 and backslash escapes.
    encoded = value.encode("utf-16-be")
    return "".join("\\u" + encoded[i:i+2].hex()
                   for i in range(0, len(encoded), 2))


def main():
    os.umask(0o077)
    props = {"storePassword": os.getenv("ANDROID_KEYSTORE_PASSWORD"),
             "keyPassword": os.getenv("ANDROID_KEY_PASSWORD"),
             "keyAlias": os.getenv("ANDROID_KEY_ALIAS")}
    encoded = os.getenv("ANDROID_KEYSTORE_BASE64")
    if not encoded or not all(props.values()):
        sys.exit("::error::Release signing requires the upload keystore, both passwords and alias.")
    try:
        data = decode_keystore(encoded)
    except (binascii.Error, ValueError):
        sys.exit("::error::Invalid ANDROID_KEYSTORE_BASE64. Encode the original upload keystore file as Base64 and replace the repository secret.")
    key = Path(os.environ["RUNNER_TEMP"]) / "sakar-upload.jks"
    with key.open("xb") as stream:
        stream.write(data)
    check = subprocess.run(
        ["keytool", "-list", "-keystore", str(key), "-storepass:env",
         "ANDROID_KEYSTORE_PASSWORD", "-alias", props["keyAlias"]],
        stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=30,
    )
    if check.returncode:
        key.unlink()
        sys.exit("::error::Keystore validation failed. Check the original file, store password and alias.")
    props["storeFile"] = str(key)
    with Path("android/key.properties").open("x", encoding="ascii") as stream:
        for name, value in props.items():
            stream.write(f"{name}={property_value(value)}\n")
    print("Upload keystore validated.")


if __name__ == "__main__":
    main()
