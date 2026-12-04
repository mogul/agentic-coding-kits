#!/bin/sh
# gh-stack-install.sh: install the `gh stack` extension and its agent skill so the
# paseo-first-mate skill can stack and merge PRs. Started in the background by the
# personal kit's startup command. See docs/decisions/0006.
#
# It never fails the sandbox: every problem is logged to $STATE_DIR/gh-stack.log and it
# exits 0. It does not install or upgrade `gh` itself (that needs root or an unpinned
# download); when `gh` is missing or too old it says so, and the first-mate skill's
# Prerequisites section covers the upgrade.
#
# Everything is pinned. The extension is a release binary that `gh` does not verify, so
# the script compares its sha256 with the digest recorded here (taken from the release's
# published asset digests) and removes it on a mismatch. The skill is pinned to the
# commit that tag v0.3.0 points at.

set -u

STACK_TAG="v0.3.0"
STACK_COMMIT="2a49e6751238633db504655d8a8eba3e433e827d"
# sha256 of the `gh-stack` binary in the v0.3.0 release, per architecture.
STACK_SHA256_LINUX_AMD64="957e822cfa7e435cd84a297cd96c419b58e51e3ac58be249762c24bd9e45099b"
STACK_SHA256_LINUX_ARM64="803ec91eeba9b2ac38827e299a79830fe75ca7284f0c28d60e6a2704bb34ed13"
# `gh skill` first shipped in gh 2.90.0.
MIN_GH="2.90.0"

STATE_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/paseo"
LOG="$STATE_DIR/gh-stack.log"
ATTEMPTS="${GH_STACK_ATTEMPTS:-3}"
mkdir -p "$STATE_DIR" 2>/dev/null || true

log() { printf '%s gh-stack: %s\n' "$(date -u +%FT%TZ)" "$*" >>"$LOG"; }

RUN_LOCK_DIR="$STATE_DIR/gh-stack.run.lock"
have_lock=""
# shellcheck disable=SC2329  # runs from the EXIT and signal traps below
cleanup() {
  [ -n "$have_lock" ] && rmdir "$RUN_LOCK_DIR" 2>/dev/null
  have_lock=""
}
trap cleanup EXIT
trap 'cleanup; exit 1' HUP INT TERM

if mkdir "$RUN_LOCK_DIR" 2>/dev/null; then
  have_lock=yes
else
  log "another installer is running ($RUN_LOCK_DIR exists); this run did nothing"
  exit 0
fi

PATH="$HOME/.local/bin:$PATH"
export PATH

command -v gh >/dev/null 2>&1 || { log "gh is not installed; nothing installed (see the first-mate skill's prerequisites)"; exit 0; }

# True when version $1 is at least $2 (both x.y.z).
version_at_least() {
  have_ifs="$IFS"; IFS=.
  # shellcheck disable=SC2086
  set -- $1 $2
  IFS="$have_ifs"
  [ "$#" -eq 6 ] || return 1
  for part in "$1" "$2" "$3" "$4" "$5" "$6"; do
    case "$part" in ""|*[!0-9]*) return 1 ;; esac
  done
  [ "$1" -gt "$4" ] && return 0
  [ "$1" -lt "$4" ] && return 1
  [ "$2" -gt "$5" ] && return 0
  [ "$2" -lt "$5" ] && return 1
  [ "$3" -ge "$6" ]
}

gh_version="$(gh --version 2>/dev/null | sed -n '1s/^gh version \([0-9][0-9.]*\).*/\1/p')"
if ! version_at_least "${gh_version:-0.0.0}" "$MIN_GH"; then
  log "gh '${gh_version:-unknown}' is older than $MIN_GH (needed for gh skill); nothing installed (see the first-mate skill's prerequisites)"
  exit 0
fi

sha256_of() {
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum "$1" 2>/dev/null | cut -d' ' -f1
  elif command -v shasum >/dev/null 2>&1; then
    shasum -a 256 "$1" 2>/dev/null | cut -d' ' -f1
  fi
}

expected_sha256() {
  case "$(uname -s 2>/dev/null)/$(uname -m 2>/dev/null)" in
    Linux/x86_64) printf '%s\n' "$STACK_SHA256_LINUX_AMD64" ;;
    Linux/aarch64|Linux/arm64) printf '%s\n' "$STACK_SHA256_LINUX_ARM64" ;;
  esac
}

extension_tag() {
  gh extension list 2>/dev/null | awk -F'\t' '$2 == "github/gh-stack" { print $3; exit }' |
    sed 's/[[:space:]]*$//'
}

extension_listed() {
  gh extension list 2>/dev/null | awk -F'\t' '$2 == "github/gh-stack" { found = 1 } END { exit !found }'
}

# Check the installed binary against the pinned digest; remove it on a mismatch and say so
# only if it is really gone. Returns 0 when the binary is verified, 1 otherwise.
verify_extension() {
  want="$1"
  bin="${XDG_DATA_HOME:-$HOME/.local/share}/gh/extensions/gh-stack/gh-stack"
  got="$(sha256_of "$bin")"
  if [ "$got" = "$want" ]; then
    return 0
  fi
  gh extension remove gh-stack >>"$LOG" 2>&1
  if extension_listed; then
    log "gh-stack extension digest '${got:-unreadable}' is not the pinned '$want' and it could NOT be removed: STILL INSTALLED, UNVERIFIED"
  else
    log "gh-stack extension REMOVED: digest '${got:-unreadable}' is not the pinned '$want'"
  fi
  return 1
}

install_extension() {
  want="$(expected_sha256)"
  if extension_listed; then
    have="$(extension_tag)"
    if [ "$have" != "$STACK_TAG" ]; then
      log "gh-stack extension already installed at '${have:-unknown}', not the pin '$STACK_TAG'; skipped, NOT changed"
      return 0
    fi
    if [ -n "$want" ] && ! verify_extension "$want"; then
      return 0
    fi
    log "gh-stack extension already installed at $have; skipped"
    return 0
  fi
  if [ -z "$want" ]; then
    log "no pinned digest for $(uname -s)/$(uname -m); the extension was NOT installed"
    return 0
  fi
  n=1
  while [ "$n" -le "$ATTEMPTS" ]; do
    gh extension install github/gh-stack --pin "$STACK_TAG" >>"$LOG" 2>&1
    status=$?
    if extension_listed; then
      if verify_extension "$want"; then
        log "gh-stack extension $STACK_TAG installed on attempt $n (digest verified)"
      fi
      return 0
    fi
    log "gh-stack extension attempt $n of $ATTEMPTS failed (exit $status); see lines above"
    [ "$n" -lt "$ATTEMPTS" ] && sleep 5
    n=$((n + 1))
  done
  log "gh-stack extension FAILED to install after $ATTEMPTS attempts"
}

install_skill() {
  skill_file="$HOME/.agents/skills/gh-stack/SKILL.md"
  if [ -f "$skill_file" ]; then
    log "gh-stack skill already present; skipped"
    return 0
  fi
  n=1
  while [ "$n" -le "$ATTEMPTS" ]; do
    gh skill install github/gh-stack gh-stack --pin "$STACK_COMMIT" --agent universal --scope user >>"$LOG" 2>&1
    status=$?
    if [ -f "$skill_file" ]; then
      if grep -qF "$STACK_COMMIT" "$skill_file"; then
        log "gh-stack skill installed at $STACK_COMMIT on attempt $n"
      else
        log "gh-stack skill installed on attempt $n but its metadata does not name $STACK_COMMIT; review $skill_file"
      fi
      return 0
    fi
    log "gh-stack skill attempt $n of $ATTEMPTS failed (exit $status); see lines above"
    [ "$n" -lt "$ATTEMPTS" ] && sleep 5
    n=$((n + 1))
  done
  log "gh-stack skill FAILED to install after $ATTEMPTS attempts"
}

install_extension
install_skill
exit 0
