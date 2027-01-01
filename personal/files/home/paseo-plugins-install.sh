#!/bin/sh
# paseo-plugins-install.sh: install the author's Paseo plugins into the sandbox's
# Paseo daemon. Started in the background by the personal kit's startup command.
#
# Needs the separate `paseo` kit (or any image with `paseo` on PATH and a daemon).
# It waits for the daemon, turns the global plugin switch on, then installs each
# plugin listed at the bottom that is not already installed. It never fails the
# sandbox: every problem is logged to $STATE_DIR/paseo-plugins.log and it exits 0.
#
# Sources are pinned on purpose. install_plugin refuses anything but a git source
# with a full 40-hex commit or an npm source with an exact version. A plain
# registry id such as xzthemeofsss/quote-notes would install whatever the registry
# points at on the day the sandbox is created.

set -u

PASEO_HOME_DIR="${PASEO_HOME:-$HOME/.paseo}"
STATE_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/paseo"
LOG="$STATE_DIR/paseo-plugins.log"
WAIT_SECONDS="${PASEO_PLUGINS_WAIT_SECONDS:-600}"
ATTEMPTS="${PASEO_PLUGINS_ATTEMPTS:-3}"
mkdir -p "$STATE_DIR" 2>/dev/null || true

log() { printf '%s paseo-plugins: %s\n' "$(date -u +%FT%TZ)" "$*" >>"$LOG"; }

PATH="$HOME/.npm-global/bin:$(npm prefix -g 2>/dev/null)/bin:$PATH"
export PATH

# One installer at a time: a second run (manual or a repeated startup) exits.
RUN_LOCK_DIR="$STATE_DIR/paseo-plugins.run.lock"
CONFIG_LOCK_DIR="$PASEO_HOME_DIR/.config-json.lock"
have_run_lock=""
have_config_lock=""
cleanup() {
  [ -n "$have_config_lock" ] && rmdir "$CONFIG_LOCK_DIR" 2>/dev/null
  have_config_lock=""
  [ -n "$have_run_lock" ] && rmdir "$RUN_LOCK_DIR" 2>/dev/null
  have_run_lock=""
}
trap cleanup EXIT
trap 'cleanup; exit 1' HUP INT TERM

if mkdir "$RUN_LOCK_DIR" 2>/dev/null; then
  have_run_lock=yes
else
  log "another installer is running ($RUN_LOCK_DIR exists); this run did nothing"
  exit 0
fi

paseo_ready() { paseo plugin ls --home "$PASEO_HOME_DIR" --json >/dev/null 2>&1; }

deadline=$(( $(date +%s) + WAIT_SECONDS ))
until command -v paseo >/dev/null 2>&1 && paseo_ready; do
  if [ "$(date +%s)" -ge "$deadline" ]; then
    log "daemon not reachable after ${WAIT_SECONDS}s (is the paseo kit applied?); no plugins installed"
    exit 0
  fi
  sleep 3
done

plugins_enabled() {
  paseo daemon config get --home "$PASEO_HOME_DIR" pluginsEnabled --json 2>/dev/null |
    grep -q '"value": *true'
}

# Same coarse lock directory the paseo kit takes around config.json writes.
enable_plugins() {
  lock_deadline=$(( $(date +%s) + 30 ))
  until mkdir "$CONFIG_LOCK_DIR" 2>/dev/null; do
    if [ "$(date +%s)" -ge "$lock_deadline" ]; then
      log "could not lock config.json; plugins left disabled"
      return 1
    fi
    sleep 1
  done
  have_config_lock=yes
  paseo daemon config set --home "$PASEO_HOME_DIR" pluginsEnabled true >>"$LOG" 2>&1
  status=$?
  rmdir "$CONFIG_LOCK_DIR" 2>/dev/null
  have_config_lock=""
  [ "$status" -eq 0 ] || { log "could not set pluginsEnabled"; return 1; }
  paseo reload --home "$PASEO_HOME_DIR" --json >>"$LOG" 2>&1
  plugins_enabled
}

if ! plugins_enabled; then
  enable_plugins || { log "plugins are not enabled; no plugins installed"; exit 0; }
  log "enabled plugins on the daemon"
fi

plugin_listed() {
  paseo plugin ls --home "$PASEO_HOME_DIR" --json 2>/dev/null | grep -qF "\"id\": \"$1\""
}

plugin_revision() {
  paseo plugin ls "$1" --home "$PASEO_HOME_DIR" --json 2>/dev/null |
    sed -n 's/.*"currentRevision": *"\([^"]*\)".*/\1/p' | head -n 1
}

plugin_status() {
  paseo plugin ls "$1" --home "$PASEO_HOME_DIR" --json 2>/dev/null |
    sed -n 's/.*"status": *"\([a-z]*\)".*/\1/p' | head -n 1
}

# install_plugin ID SOURCE PIN
#   git:owner/repo  PIN is a full 40-hex commit
#   npm:package     PIN is an exact x.y.z version
# Any other shape is refused, so an unpinned install cannot be added by accident.
install_plugin() {
  id="$1"; source="$2"; pin="${3:-}"
  case "$source" in
    git:*)
      repo="${source#git:}"
      case "$repo" in
        ""|/*|*/|*/*/*|*..*|*[!A-Za-z0-9_./-]*) log "$id REFUSED: git source must be git:owner/repo, got '$source'"; return 0 ;;
        */*) : ;;
        *) log "$id REFUSED: git source must be git:owner/repo, got '$source'"; return 0 ;;
      esac
      case "$pin" in
        *[!0-9a-f]*|"") log "$id REFUSED: git source needs a full lowercase commit SHA, got '$pin'"; return 0 ;;
      esac
      [ "${#pin}" -eq 40 ] || { log "$id REFUSED: commit pin must be 40 hex characters, got '$pin'"; return 0; }
      target="$source"
      ;;
    npm:*)
      pkg="${source#npm:}"
      case "$pkg" in
        ""|*[!A-Za-z0-9_./@-]*|?*@*|*..*|*/*/*) log "$id REFUSED: npm source must be npm:package or npm:@scope/package with no version, got '$source'"; return 0 ;;
      esac
      case "$pin" in
        [0-9]*.[0-9]*.[0-9]*) : ;;
        *) log "$id REFUSED: npm source needs an exact x.y.z version, got '$pin'"; return 0 ;;
      esac
      case "$pin" in
        *[!0-9.]*|*..*|.*|*.) log "$id REFUSED: npm version must be digits and dots only, got '$pin'"; return 0 ;;
      esac
      target="$source@$pin"
      ;;
    *) log "$id REFUSED: source must be git:owner/repo or npm:package, got '$source'"; return 0 ;;
  esac

  if plugin_listed "$id"; then
    have="$(plugin_revision "$id")"
    if [ -n "$have" ] && [ "$have" != "$pin" ]; then
      log "$id already installed at '$have', not the pin '$pin' (status: $(plugin_status "$id")); skipped, NOT changed"
    else
      log "$id already installed (status: $(plugin_status "$id")); skipped"
    fi
    return 0
  fi

  install_deadline=$(( $(date +%s) + WAIT_SECONDS ))
  n=1
  while [ "$n" -le "$ATTEMPTS" ]; do
    # A daemon restart (the paseo kit does one when it pins the worktree root) can
    # land mid-install; wait for it to answer again before each attempt.
    until paseo_ready; do
      [ "$(date +%s)" -ge "$install_deadline" ] && break
      sleep 3
    done
    case "$source" in
      git:*) paseo plugin install --home "$PASEO_HOME_DIR" --id "$id" --ref "$pin" "$target" >>"$LOG" 2>&1 ;;
      *)     paseo plugin install --home "$PASEO_HOME_DIR" --id "$id" "$target" >>"$LOG" 2>&1 ;;
    esac
    install_status=$?
    if plugin_listed "$id"; then
      log "$id installed from $target${pin:+ ($pin)} on attempt $n (exit $install_status); status: $(plugin_status "$id")"
      return 0
    fi
    log "$id attempt $n of $ATTEMPTS failed (exit $install_status); see lines above"
    [ "$n" -lt "$ATTEMPTS" ] && sleep 5
    n=$((n + 1))
  done
  log "$id FAILED to install from $target after $ATTEMPTS attempts"
}

# Skill Hub sources. Skill Hub lists local directories only (no URL, ref or pin),
# so a source that lives on GitHub is cloned here first. skill_sources collects
# the directories to list; add_skill_source refuses anything that is not safe to
# write into the JSON config below.
SKILL_SOURCES_DIR="${PASEO_SKILL_SOURCES_DIR:-$HOME/.local/share/skill-sources}"
skill_sources=""

add_skill_source() {
  case "$1" in
    ""|*[!A-Za-z0-9_./~-]*) log "skill source REFUSED: unsafe path '$1'"; return 0 ;;
  esac
  skill_sources="${skill_sources}${skill_sources:+
}$1"
}

# clone_skill_source NAME OWNER/REPO SHA [PATH]
#   Clones https://github.com/OWNER/REPO at the full 40-hex commit SHA into
#   $SKILL_SOURCES_DIR/NAME, checking out only PATH when given, and lists
#   NAME/PATH as a Skill Hub source. Like install_plugin it refuses anything
#   unpinned, never moves an existing checkout, and never fails the sandbox.
clone_skill_source() {
  name="$1"; repo="$2"; pin="${3:-}"; sub="${4:-}"
  case "$name" in
    ""|.*|*[!A-Za-z0-9_.-]*) log "skill source REFUSED: name must be letters, digits, '.', '_' or '-', got '$name'"; return 0 ;;
  esac
  case "$repo" in
    ""|/*|*/|*/*/*|*..*|*[!A-Za-z0-9_./-]*) log "skill source $name REFUSED: repo must be owner/repo, got '$repo'"; return 0 ;;
    */*) : ;;
    *) log "skill source $name REFUSED: repo must be owner/repo, got '$repo'"; return 0 ;;
  esac
  case "$pin" in
    *[!0-9a-f]*|"") log "skill source $name REFUSED: needs a full lowercase commit SHA, got '$pin'"; return 0 ;;
  esac
  [ "${#pin}" -eq 40 ] || { log "skill source $name REFUSED: commit pin must be 40 hex characters, got '$pin'"; return 0; }
  case "$sub" in
    /*|*..*|*[!A-Za-z0-9_./-]*) log "skill source $name REFUSED: path must be relative, got '$sub'"; return 0 ;;
  esac

  dest="$SKILL_SOURCES_DIR/$name"
  src_dir="$dest${sub:+/$sub}"

  if [ -e "$dest" ]; then
    have="$(git -C "$dest" rev-parse HEAD 2>/dev/null)"
    if [ "$have" = "$pin" ]; then
      log "skill source $name already at $pin; skipped"
    else
      log "skill source $name is at '${have:-unknown}', not the pin '$pin'; skipped, NOT changed"
    fi
    [ -d "$src_dir" ] && add_skill_source "$src_dir"
    return 0
  fi
  command -v git >/dev/null 2>&1 || { log "skill source $name: git not found; not cloned"; return 0; }

  tmp="$dest.tmp.$$"
  n=1
  while [ "$n" -le "$ATTEMPTS" ]; do
    rm -rf "$tmp"
    if mkdir -p "$SKILL_SOURCES_DIR" && mkdir "$tmp" &&
       GIT_TERMINAL_PROMPT=0 git -C "$tmp" init -q >>"$LOG" 2>&1 &&
       GIT_TERMINAL_PROMPT=0 git -C "$tmp" remote add origin "https://github.com/$repo.git" >>"$LOG" 2>&1 &&
       { [ -z "$sub" ] || GIT_TERMINAL_PROMPT=0 git -C "$tmp" sparse-checkout set --cone "$sub" >>"$LOG" 2>&1; } &&
       GIT_TERMINAL_PROMPT=0 git -C "$tmp" fetch -q --depth 1 origin "$pin" >>"$LOG" 2>&1 &&
       GIT_TERMINAL_PROMPT=0 git -C "$tmp" -c advice.detachedHead=false checkout -q FETCH_HEAD >>"$LOG" 2>&1 &&
       [ "$(git -C "$tmp" rev-parse HEAD 2>/dev/null)" = "$pin" ] &&
       mv "$tmp" "$dest" 2>>"$LOG"; then
      log "skill source $name cloned from $repo at $pin (path: ${sub:-/}) on attempt $n"
      add_skill_source "$src_dir"
      return 0
    fi
    log "skill source $name attempt $n of $ATTEMPTS failed; see lines above"
    rm -rf "$tmp"
    [ "$n" -lt "$ATTEMPTS" ] && sleep 5
    n=$((n + 1))
  done
  log "skill source $name FAILED to clone $repo at $pin after $ATTEMPTS attempts"
}

# Skill Hub keeps its config in $XDG_CONFIG_HOME/paseo-skill-hub/config.json
# (default ~/.config/...) and re-reads it on each request. Written only when
# absent, so a later edit in its UI survives a restart; a changed source list
# here does not reach an existing config. It only lists sources: no link is
# created until someone deploys.
seed_skill_hub_config() {
  case "${XDG_CONFIG_HOME:-}" in /*) cfg_home="$XDG_CONFIG_HOME" ;; *) cfg_home="$HOME/.config" ;; esac
  cfg="$cfg_home/paseo-skill-hub/config.json"
  if [ -e "$cfg" ]; then
    log "skill-hub config exists ($cfg); left alone"
    return 0
  fi
  list=""
  while IFS= read -r src; do
    [ -n "$src" ] || continue
    list="${list:+$list, }\"$src\""
  done <<EOF_SOURCES
$skill_sources
EOF_SOURCES
  tmp="$cfg.$$.tmp"
  if (umask 077; mkdir -p "$cfg_home/paseo-skill-hub" &&
      printf '%s\n' '{' '  "version": 2,' '  "values": {' \
        "    \"sources\": [$list]," \
        '    "targets": [' \
        '      { "id": "shared", "name": "", "path": "~/.agents/skills" },' \
        '      { "id": "claude", "name": "", "path": "~/.claude/skills" }' \
        '    ],' '    "language": "system"' '  }' '}' >"$tmp") 2>>"$LOG" &&
     mv "$tmp" "$cfg" 2>>"$LOG"; then
    log "seeded skill-hub config with sources: $(printf '%s' "$skill_sources" | tr '\n' ' ')"
  else
    rm -f "$tmp" 2>/dev/null
    log "could not seed skill-hub config at $cfg"
  fi
}

# Every plugin below was source-reviewed at its pin. Pins are the upstream default
# branch heads on 2026-12-16.

# Mermaid 0.6.0 (npm). Client-only: no server entry, network or subprocess.
# npm tarball sha512 reviewed:
# ajCQpoInALLGPxgjleaBv7SS+/yPpZzTWkGoAaTzjC1t0/jE87dnI/3taCphyx0i6+3PjZVx3/EDp0wy+ZDxlw==
install_plugin mermaid npm:paseo-plugin-mermaid 0.6.0

# Emoji v0.1.0 by YoseptF. Client-only composer autocomplete; no server entry,
# runtime dependencies, or build commands.
install_plugin emoji git:YoseptF/paseo-emoji 425e37563234d05a3ceaf15040db221625537db9

# Agent Office v0.4.0 by gyuha. Observes agent metadata and renders embedded assets;
# no file writes, commands, or external service requests. Needs Paseo 0.15.2+.
install_plugin agent-office git:gyuha/agent-office 9b66374d51318311ca6959b3c7c2307e8bb74957

# Agent Lobby v0.1.7 by linhmh8. Client-only pixel-art office; no server entry or
# build commands. Needs Paseo 0.11.2+.
install_plugin lobby git:linhmh8/agent-lobby 411692e3b61dcd5d4c182279769e6e4d0776ec97

# A2UI v0.1.0 by JoeHutchinson. Server tool plus client renderer; no subprocess,
# network or build commands. Needs Paseo 0.17.3+.
install_plugin a2ui git:JoeHutchinson/paseo-a2ui 82f3a2be3f3323ab701bb192ea002c7c64cbdda0

# Better Paseo v1.12.0 by roundreddot. Its manifest runs `npm ci --omit=dev
# --ignore-scripts` and `node scripts/build-client.mjs --install` at install, from a
# lockfile whose packages all resolve from registry.npmjs.org. Its server reads under
# the home directory, writes small state files, and can open editors. Link-title
# hover fetches and update/agent-version checks contact external hosts (checks are on
# by default); translation runs only on request, and Google site icons are off by
# default. The sandbox allow-list blocks hosts outside its list. Needs Paseo 0.20.0+.
install_plugin better-paseo git:roundreddot/better-paseo f0475c80e9918bf095b92a8501732637e4d2f514

# Custom Title v0.3.0 by NightWatcher314. Server code runs the local `paseo` CLI
# (15 s timeout) to rename agents and optionally rename the active Tab; no network
# or build commands. Needs Paseo 0.16.0+.
install_plugin paseo-custom-title git:NightWatcher314/paseo-custom-title 6bf05d526ef00d0c9f7d0d493473d8937f0b76b7

# Skill Hub sources, listed in its config just below: the playbook's skills, and
# a pinned clone of GSA-TTS/agentic-coding-patterns (CC0-1.0), .agents/skills only:
# 30 skills, 18 of them one folder down (communications/, frontend/, meta/,
# outreach/). Pinned to the default-branch head on 2026-12-16; Skill Hub deploys
# each skill as a flat link, and only when selected.
# The literal ~ is intended: Skill Hub expands it against the daemon user's home.
# shellcheck disable=SC2088
add_skill_source "~/.agentic-coding-playbook/skills"
clone_skill_source agentic-coding-patterns GSA-TTS/agentic-coding-patterns bd7ec3aa01baa18aec4cbe751018a22fa8fb74c9 .agents/skills
seed_skill_hub_config

# Skill Hub v0.2.3 by LucasLan666666. Server code scans configured skill sources
# (runs `git`) and creates or removes symlinks in ~/.agents/skills, ~/.claude/skills
# and other target directories. Needs Paseo 0.17.4+. Its config is seeded just
# before this install with the sources above.
install_plugin skill-hub git:LucasLan666666/paseo-skill-hub 0301645422dd3623969c9d55fcd1d36105443072

# Tree Sidebar v0.23.0 by NightWatcher314. Server code runs `git` for worktree
# lookups, reads local Claude Code output when the task panel is open, and opens a
# local WebSocket to the daemon; no build commands or external network. Needs
# Paseo 0.21.0+.
install_plugin tree-sidebar git:NightWatcher314/paseo-tree-sidebar 0000bc3f666e73187663d69f03bd421bc702495a

exit 0
