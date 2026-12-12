#!/usr/bin/env python3
"""Copy checksum-pinned native release packages into a fresh site."""
import hashlib
import json
from pathlib import Path
import re
import subprocess
import sys
import userspace

BASE = "https://github.com/gaokun3/packages/releases/download"
FORMATS = {"deb": ("apt", ".deb"), "rpm": ("rpm", ".rpm"), "arch": ("arch", ".pkg.tar.zst")}
ROOT = Path(__file__).resolve().parent


def download(url, path, sha256, size=None):
    if not re.fullmatch(r"[0-9a-f]{64}", sha256):
        raise ValueError(f"Invalid SHA256: {url}")
    subprocess.run(["curl", "-fsSL", "--proto", "=https", "--proto-redir", "=https", "--retry", "3", "-o", str(path), url], check=True)
    with path.open("rb") as f:
        actual = hashlib.file_digest(f, "sha256").hexdigest()
    if actual != sha256 or (size is not None and path.stat().st_size != size):
        raise ValueError(f"Checksum/size mismatch: {url}")


def main():
    out = Path(sys.argv[1])
    out.mkdir(parents=True, exist_ok=False)
    for subdir, _ in FORMATS.values():
        (out / subdir).mkdir()
    (out / "manifests").mkdir()
    components = set()
    pins = {}
    for line in (ROOT / "releases.env").read_text().splitlines():
        if not line.strip() or line.lstrip().startswith("#"):
            continue
        fields = line.split()
        if len(fields) == 3:
            key, tag, sha256 = fields
            if key in pins:
                raise ValueError(key)
            pins[key] = tag, sha256
            continue
        tag, sha256 = fields
        if not re.fullmatch(r"(?:kernel|firmware|support)-v[0-9A-Za-z.-]+", tag):
            raise ValueError(f"Invalid release tag: {tag}")
        component = tag.split("-v", 1)[0]
        if component in components:
            raise ValueError(f"Duplicate component: {component}")
        components.add(component)
        path = out / "manifests" / (tag + ".json")
        download(f"{BASE}/{tag}/manifest.json", path, sha256)
        m = json.loads(path.read_text())
        if m["tag"] != tag or m["component"] != component or set(m["formats"]) != set(FORMATS):
            raise ValueError(f"Manifest mismatch: {tag}")
        for fmt, (subdir, suffix) in FORMATS.items():
            for item in m["formats"][fmt]:
                name, asset = item["file"], item["asset"]
                if not re.fullmatch(r"[A-Za-z0-9_.+~-]+", name) or not name.endswith(suffix) or not re.fullmatch(r"[A-Za-z0-9_.-]+", asset) or not asset.endswith(suffix):
                    raise ValueError(f"Invalid filename: {name}")
                dest = out / subdir / name
                if dest.exists():
                    raise ValueError(f"Duplicate package: {name}")
                download(f"{BASE}/{tag}/{asset}", dest, item["sha256"], item["size"])
    if components != {"kernel", "firmware", "support"}:
        raise ValueError("Expected kernel, firmware and support releases")
    userspace.stage(out, pins, download, BASE, FORMATS)
    (out / "manifests/releases.env").write_bytes((ROOT / "releases.env").read_bytes())
    print("Verified all pinned native packages")


if __name__ == "__main__":
    main()
