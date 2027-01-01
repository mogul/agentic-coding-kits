#!/usr/bin/env python3
"""Install a checksum-pinned official Antigravity binary, without shell setup."""

import argparse
import hashlib
import os
import platform
import shutil
import tarfile
import tempfile
import urllib.request
from pathlib import Path

VERSION = "1.6.7"
BUILD = "6098544143237120"
PINS = {
    "aarch64": (
        "linux-arm/cli_linux_arm64.tar.gz",
        "07912ba513449f8804faf28dccf258482a104121f1c661f517f61dba1518533abcccef3451ef7b0463648a7260745ef2f088964a1c2de82d9727aacbab57eddd",
    ),
    "x86_64": (
        "linux-x64/cli_linux_x64.tar.gz",
        "2de21550d8eebf98b21e7c5bbb430dadece3dc66a1ae021cab3feeab2fe42b76fc5729f446f4d7158f645225034b78465dcbdbcda4b7cab20500744de58fba6b",
    ),
}


def extract(archive, digest, destination):
    with archive.open("rb") as source:
        if hashlib.file_digest(source, "sha512").hexdigest() != digest:
            raise ValueError("Antigravity archive checksum mismatch")
    with tarfile.open(archive, "r:gz") as bundle:
        members = [m for m in bundle.getmembers() if m.name == "antigravity"]
        if len(members) != 1 or not members[0].isreg() or not 1 <= members[0].size <= 500_000_000:
            raise ValueError("archive must contain one bounded regular CLI binary")
        with bundle.extractfile(members[0]) as source, destination.open("xb") as target:
            shutil.copyfileobj(source, target)
    destination.chmod(0o755)


def install():
    if os.geteuid() == 0 or platform.system() != "Linux" or platform.machine() not in PINS:
        raise ValueError("install as the agent on Linux ARM64 or x64")
    platform_path, digest = PINS[platform.machine()]
    prefix = Path.home() / ".local/share/acq/antigravity"
    prefix.mkdir(parents=True, exist_ok=True)
    marker = prefix / "installed"
    if marker.is_file() and marker.read_text() == VERSION + ":" + digest and (prefix / "agy").is_file():
        return
    url = f"https://storage.googleapis.com/antigravity-public/antigravity-cli/{VERSION}-{BUILD}/{platform_path}"
    with tempfile.TemporaryDirectory(prefix="install-", dir=prefix) as directory:
        stage = Path(directory)

        class NoRedirect(urllib.request.HTTPRedirectHandler):
            def redirect_request(self, *args):
                raise ValueError("unexpected Antigravity download redirect")

        with (
            urllib.request.build_opener(NoRedirect).open(url, timeout=120) as response,
            (stage / "cli.tgz").open("xb") as target,
        ):  # noqa: S310 -- fixed official URL, redirects denied
            total = 0
            while chunk := response.read(1024 * 1024):
                total += len(chunk)
                if total > 500_000_000:
                    raise ValueError("CLI archive exceeds size limit")
                target.write(chunk)
        extract(stage / "cli.tgz", digest, stage / "agy")
        os.replace(stage / "agy", prefix / "agy")
        marker.write_text(VERSION + ":" + digest)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--apply", action="store_true")
    if parser.parse_args().apply:
        install()
    else:
        print(f"Would install Antigravity {VERSION} in the agent home")
