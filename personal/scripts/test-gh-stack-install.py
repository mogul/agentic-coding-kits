#!/usr/bin/env python3
"""Offline tests for gh-stack-install.sh (the personal kit's startup step).

`gh` is a fake executable on PATH, so nothing here touches the network or installs anything.
The pinned digests belong to real release binaries that cannot be reproduced offline, so the
"digest matches" case runs a temporary copy of the script with the digest lines replaced by
the digest of the fake binary. Every other case runs the shipped script unchanged.

Usage: personal/scripts/test-gh-stack-install.py
"""

from __future__ import annotations

import hashlib
import os
import re
import shutil
import stat
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

sys.dont_write_bytecode = True

KIT = Path(__file__).resolve().parents[1]
SCRIPT = KIT / "files/home/gh-stack-install.sh"
FAKE_BINARY = b"fake gh-stack binary\n"
FAKE_BINARY_SHA = hashlib.sha256(FAKE_BINARY).hexdigest()

FAKE_GH = """#!/bin/sh
echo "$*" >> "$FAKE_DIR/calls.log"
data="${XDG_DATA_HOME:-$HOME/.local/share}"
case "$1 $2" in
  "--version "*|"--version")
    echo "gh version ${FAKE_GH_VERSION:-2.102.1} (2026-10-20)"; exit 0 ;;
esac
case "$1" in
  --version) echo "gh version ${FAKE_GH_VERSION:-2.102.1} (2026-10-20)"; exit 0 ;;
esac
if [ "$1 $2" = "extension list" ]; then
  if [ -f "$data/gh/extensions/gh-stack/gh-stack" ]; then
    printf 'gh stack\\tgithub/gh-stack\\t%s\\n' "${FAKE_INSTALLED_TAG:-v0.3.0}"
  fi
  exit 0
fi
if [ "$1 $2" = "extension install" ]; then
  [ -n "${FAKE_INSTALL_FAILS:-}" ] && { echo "network down" >&2; exit 1; }
  mkdir -p "$data/gh/extensions/gh-stack"
  printf 'fake gh-stack binary\\n' > "$data/gh/extensions/gh-stack/gh-stack"
  exit 0
fi
if [ "$1 $2" = "extension remove" ]; then
  [ -n "${FAKE_REMOVE_FAILS:-}" ] && { echo "cannot remove" >&2; exit 1; }
  rm -rf "$data/gh/extensions/gh-stack"
  exit 0
fi
if [ "$1 $2" = "skill install" ]; then
  [ -n "${FAKE_INSTALL_FAILS:-}" ] && { echo "network down" >&2; exit 1; }
  pin=""
  while [ "$#" -gt 0 ]; do
    [ "$1" = "--pin" ] && pin="$2"
    shift
  done
  mkdir -p "$HOME/.agents/skills/gh-stack"
  printf -- '---\\nmetadata:\\n    github-pinned: %s\\n---\\n' "$pin" > "$HOME/.agents/skills/gh-stack/SKILL.md"
  exit 0
fi
echo "fake gh: unsupported: $*" >&2
exit 1
"""


class InstallCase(unittest.TestCase):
    def setUp(self):
        self._tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self._tmp.cleanup)
        self.root = Path(self._tmp.name)
        self.home = self.root / "home"
        self.fake = self.root / "fake"
        self.bin = self.root / "bin"
        for path in (self.home, self.fake, self.bin):
            path.mkdir()
        gh = self.bin / "gh"
        gh.write_text(FAKE_GH)
        gh.chmod(gh.stat().st_mode | stat.S_IXUSR)
        # Only the tools the script needs, so the real gh can never be reached.
        self.tools = self.root / "tools"
        self.tools.mkdir()
        for name in (
            "sh",
            "date",
            "mkdir",
            "rmdir",
            "rm",
            "sed",
            "cut",
            "awk",
            "grep",
            "uname",
            "sleep",
            "sha256sum",
            "cat",
        ):
            found = shutil.which(name)
            if found:
                (self.tools / name).symlink_to(found)
        self.script = SCRIPT

    def use_matching_digest(self):
        text = SCRIPT.read_text()
        text = re.sub(r'^(STACK_SHA256_LINUX_[A-Z0-9_]+)=".*"$', rf'\1="{FAKE_BINARY_SHA}"', text, flags=re.M)
        self.script = self.root / "gh-stack-install-test.sh"
        self.script.write_text(text)

    def run_script(self, **more):
        env = {
            "HOME": str(self.home),
            "PATH": os.pathsep.join([str(self.bin), str(self.tools)]),
            "FAKE_DIR": str(self.fake),
            "GH_STACK_ATTEMPTS": "2",
        }
        env.update(more)
        return subprocess.run(  # noqa: S603 -- fixed local script and a fake gh
            [str(self.tools / "sh"), str(self.script)],
            capture_output=True,
            text=True,
            env=env,
            timeout=120,
            check=False,
        )

    def log(self):
        path = self.home / ".local/state/paseo/gh-stack.log"
        return path.read_text() if path.exists() else ""

    def calls(self):
        path = self.fake / "calls.log"
        return path.read_text() if path.exists() else ""

    def extension_binary(self):
        return self.home / ".local/share/gh/extensions/gh-stack/gh-stack"

    def skill_file(self):
        return self.home / ".agents/skills/gh-stack/SKILL.md"


@unittest.skipUnless(
    os.uname().sysname == "Linux" and os.uname().machine in ("x86_64", "aarch64", "arm64"),
    "the pinned digests cover Linux x86_64 and arm64",
)
class GhStackInstallTests(InstallCase):
    def test_installs_the_extension_and_skill_at_the_pins(self):
        self.use_matching_digest()
        out = self.run_script()
        self.assertEqual(out.returncode, 0, out.stderr)
        self.assertTrue(self.extension_binary().exists())
        self.assertTrue(self.skill_file().exists())
        self.assertIn("extension install github/gh-stack --pin v0.3.0", self.calls())
        self.assertIn(
            "skill install github/gh-stack gh-stack --pin 2a49e6751238633db504655d8a8eba3e433e827d"
            " --agent universal --scope user",
            self.calls(),
        )
        self.assertIn("digest verified", self.log())

    def test_a_digest_mismatch_removes_the_extension(self):
        out = self.run_script()
        self.assertEqual(out.returncode, 0, out.stderr)
        self.assertFalse(self.extension_binary().exists(), "an unverified binary must not be left installed")
        self.assertIn("REMOVED", self.log())
        self.assertIn("extension remove gh-stack", self.calls())

    def test_a_removal_that_fails_is_not_reported_as_removed(self):
        self.run_script(FAKE_REMOVE_FAILS="1")
        self.assertTrue(self.extension_binary().exists())
        self.assertIn("STILL INSTALLED, UNVERIFIED", self.log())
        self.assertNotIn("REMOVED:", self.log())

    def test_an_installed_extension_with_the_wrong_digest_is_removed_on_the_next_run(self):
        self.use_matching_digest()
        self.run_script()
        self.extension_binary().write_bytes(b"tampered\n")
        out = self.run_script()
        self.assertEqual(out.returncode, 0, out.stderr)
        self.assertFalse(self.extension_binary().exists())
        self.assertIn("REMOVED", self.log())

    def test_the_shipped_digest_matches_this_machines_architecture(self):
        text = SCRIPT.read_text()
        wanted = {"x86_64": "AMD64", "aarch64": "ARM64", "arm64": "ARM64"}[os.uname().machine]
        pinned = re.search(rf'^STACK_SHA256_LINUX_{wanted}="([0-9a-f]{{64}})"$', text, flags=re.M).group(1)
        case = re.search(r"expected_sha256\(\) \{(.*?)\n\}", text, flags=re.S).group(1)
        arch_lines = [line for line in case.splitlines() if os.uname().machine in line]
        self.assertTrue(arch_lines, "no case line for this architecture")
        self.assertIn(f"STACK_SHA256_LINUX_{wanted}", arch_lines[0])
        self.assertEqual(len(pinned), 64)

    def test_a_second_run_changes_nothing(self):
        self.use_matching_digest()
        self.run_script()
        before = self.calls()
        out = self.run_script()
        self.assertEqual(out.returncode, 0, out.stderr)
        self.assertNotIn("install", self.calls()[len(before) :])
        self.assertIn("already installed at v0.3.0; skipped", self.log())
        self.assertIn("skill already present; skipped", self.log())

    def test_a_different_installed_version_is_reported_not_changed(self):
        self.use_matching_digest()
        self.run_script()
        before = self.calls()
        self.run_script(FAKE_INSTALLED_TAG="v0.2.1")
        self.assertNotIn("extension install", self.calls()[len(before) :])
        self.assertIn("NOT changed", self.log())

    def test_a_failing_install_exits_zero_and_logs_every_attempt(self):
        self.use_matching_digest()
        out = self.run_script(FAKE_INSTALL_FAILS="1")
        self.assertEqual(out.returncode, 0, out.stderr)
        self.assertIn("attempt 2 of 2 failed", self.log())
        self.assertIn("extension FAILED to install", self.log())
        self.assertIn("skill FAILED to install", self.log())

    def test_an_old_gh_installs_nothing(self):
        out = self.run_script(FAKE_GH_VERSION="2.89.9")
        self.assertEqual(out.returncode, 0, out.stderr)
        self.assertNotIn("install", self.calls())
        self.assertIn("older than 2.90.0", self.log())

    def test_the_minimum_gh_version_is_allowed(self):
        self.use_matching_digest()
        self.run_script(FAKE_GH_VERSION="2.90.0")
        self.assertIn("extension install", self.calls())

    def test_a_missing_gh_exits_zero_with_a_message(self):
        (self.bin / "gh").unlink()
        out = self.run_script()
        self.assertEqual(out.returncode, 0, out.stderr)
        self.assertIn("gh is not installed", self.log())

    def test_a_second_concurrent_run_exits_at_the_lock(self):
        lock = self.home / ".local/state/paseo/gh-stack.run.lock"
        lock.mkdir(parents=True)
        out = self.run_script()
        self.assertEqual(out.returncode, 0, out.stderr)
        self.assertNotIn("install", self.calls())
        self.assertIn("another installer is running", self.log())
        self.assertTrue(lock.exists(), "a run that did not take the lock must not remove it")

    def test_a_normal_run_leaves_no_lock_behind(self):
        self.use_matching_digest()
        self.run_script()
        self.assertFalse((self.home / ".local/state/paseo/gh-stack.run.lock").exists())


class ShippedPinTests(unittest.TestCase):
    def test_pins_are_full_and_unfloating(self):
        text = SCRIPT.read_text()
        self.assertRegex(text, re.compile(r'^STACK_TAG="v\d+\.\d+\.\d+"$', re.M), "the extension tag must be exact")
        self.assertRegex(
            text, re.compile(r'^STACK_COMMIT="[0-9a-f]{40}"$', re.M), "the skill commit must be a full SHA"
        )
        digests = re.findall(r'^STACK_SHA256_LINUX_[A-Z0-9_]+="([0-9a-f]{64})"$', text, flags=re.M)
        self.assertEqual(len(digests), 2)
        self.assertEqual(len(set(digests)), 2, "each architecture needs its own digest")

    def test_installs_always_name_a_pin(self):
        lines = [
            line.strip()
            for line in SCRIPT.read_text().splitlines()
            if re.search(r"\bgh (extension|skill) install\b", line) and not line.lstrip().startswith("#")
        ]
        self.assertEqual(len(lines), 2, lines)
        for line in lines:
            self.assertIn("--pin", line)

    def test_the_script_is_executable_and_posix_sh(self):
        self.assertTrue(os.access(SCRIPT, os.X_OK))
        sh = shutil.which("dash") or "sh"
        done = subprocess.run([sh, "-n", str(SCRIPT)], capture_output=True, text=True, check=False)  # noqa: S603
        self.assertEqual(done.returncode, 0, done.stderr)


if __name__ == "__main__":
    unittest.main(verbosity=2)
