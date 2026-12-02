#!/usr/bin/env bash
# oh.sh — OpenHands Agent Canvas on a shared machine (Linux) or an Apple silicon Mac.
# No chmod, no chown, no root, nothing written outside your own $HOME.
set -euo pipefail

# ── config ───────────────────────────────────────────────────────────────────
IMAGE="${OPENHANDS_IMAGE:-ghcr.io/openhands/agent-canvas:latest}"
HOST_PORT="${OPENHANDS_PORT:-8871}"
BIND_ADDR="${OPENHANDS_BIND:-127.0.0.1}"
PROJECTS_DIR="${OPENHANDS_PROJECTS:-$HOME/projects}"

# Local llama-server (see llm/*/run.sh), reached from the container as
# host.docker.internal. On Docker Desktop that name is proxied to the HOST'S
# LOOPBACK, so a server bound to 127.0.0.1 on the Mac is reachable — on native
# Linux it is not (see the check below).
LLM_PORT="${LLM_PORT:-8123}"
LLM_HOSTNAME="host.docker.internal"

# Host directory that becomes the container's $HOME. Deliberately NOT under
# /home/openhands: that directory belongs to the image's uid 10001 and is
# owner-only, so anything mounted inside it is unreachable for us.
OH_HOME="${OPENHANDS_HOME:-$HOME/openhands-home}"
CHOME=/home/openhands                     # where OH_HOME appears inside
CONTAINER_NAME="openhands-${USER:-$(id -un)}"

case "$(uname -s)" in
  Darwin) HOST_OS=macos ;;
  Linux)  HOST_OS=linux ;;
  *)      HOST_OS=unknown ;;
esac

mkdir -p "$OH_HOME/.openhands" "$PROJECTS_DIR"

# ── 0. the daemon must be up before anything else makes sense ────────────────
if ! docker info >/dev/null 2>&1; then
  echo "✗ the Docker daemon is not responding." >&2
  if [ "$HOST_OS" = macos ]; then
    echo "  Start Docker Desktop (or: colima start --memory 8 --cpu 6), then retry." >&2
  else
    echo "  Start Docker, and check your user can reach the socket." >&2
  fi
  exit 1
fi

# ── macOS: Docker Desktop shares /Users and /Volumes by default, little else ──
if [ "$HOST_OS" = macos ]; then
  for d in "$OH_HOME" "$PROJECTS_DIR"; do
    case "$d" in
      /Users/*|/Volumes/*) ;;
      *) echo "WARNING: $d is outside /Users and /Volumes — add it under" \
              "Docker Desktop > Settings > Resources > File sharing." >&2 ;;
    esac
  done
fi

# ── one-time: adopt the image's pristine home (dotfiles, tool caches) ────────
# Runs as the image's own user (10001), which owns /home/openhands and can read
# it; tar extracts on the host as *you*, so everything lands owned by you.
# (BSD tar on macOS reads the GNU tar stream from the container without fuss.)
if [ ! -e "$OH_HOME/.oh-seeded" ]; then
  echo "• seeding $OH_HOME from the image's home directory (first run only)"
  if docker run --rm --entrypoint tar "$IMAGE" -C /home/openhands -cf - . 2>/dev/null \
       | tar -C "$OH_HOME" -xf - 2>/dev/null; then
    chmod -R u+rwX "$OH_HOME"
    touch "$OH_HOME/.oh-seeded"
  fi
fi

# ── flags shared by the pre-flight checks and the real run ───────────────────
FLAGS=(
  --user "$(id -u):$(id -g)"
  -e "HOME=$CHOME"
  -e USER=openhands -e LOGNAME=openhands
  -w "$CHOME"
  -v "$OH_HOME:$CHOME"
  -v "$OH_HOME/.openhands:$CHOME/.openhands"
  -v "$PROJECTS_DIR:/projects"
)

# host.docker.internal is built into Docker Desktop and proxied to the host's
# loopback. Native Linux has no such name, so map it to the bridge gateway
# there. NOT done on macOS: an /etc/hosts entry would shadow Desktop's own
# mapping (which points at the loopback proxy) with the VM's gateway address.
if [ "$HOST_OS" != macos ]; then
  FLAGS+=(--add-host host.docker.internal:host-gateway)
fi

# ── pre-flight: prove writability WITHOUT deleting anything ──────────────────
# Creates a uniquely-named EMPTY directory and removes it with `rmdir`.
# No `rm`, no `-r`, no globs, nothing that can affect a pre-existing file.
echo "• pre-flight: write test in \$HOME and /projects"
if ! docker run --rm "${FLAGS[@]}" --entrypoint /bin/sh "$IMAGE" -c '
      set -eu
      for d in "$HOME" /projects; do
        [ -d "$d" ] || { echo "  missing directory: $d" >&2; exit 1; }
        [ -w "$d" ] && [ -x "$d" ] || { echo "  not writable: $d" >&2; exit 1; }
        t=$(mktemp -d "$d/.oh-writetest.XXXXXX") || { echo "  cannot create in: $d" >&2; exit 1; }
        rmdir "$t" || { echo "  cannot clean up test dir in: $d" >&2; exit 1; }
        echo "  writable: $d"
      done
    '; then
  echo >&2
  echo "✗ pre-flight FAILED — the container cannot write to your directories." >&2
  # Diagnostics are strictly READ-ONLY: id, stat, ls. Nothing is created or removed.
  docker run --rm "${FLAGS[@]}" --entrypoint /bin/sh "$IMAGE" -c '
      id
      echo "HOME=$HOME"
      stat -c "%a %u:%g %n" / /home /home/openhands "$HOME" /projects 2>&1
      ls -lnd "$HOME" /projects 2>&1
    ' || true
  echo >&2
  case "$HOST_OS" in
    macos)
      echo "  On macOS this is the file-sharing layer, not a uid problem: the" >&2
      echo "  container sees whatever owner VirtioFS/gRPC-FUSE synthesizes." >&2
      echo "  Try Settings > General > the other file-sharing mode, and check" >&2
      echo "  that both paths are under /Users (see File sharing above)." >&2
      ;;
    *)
      echo "  If a mount shows an owner other than uid $(id -u), your daemon remaps" >&2
      echo "  UIDs (rootless / userns-remap). See the fallbacks in the notes." >&2
      ;;
  esac
  exit 1
fi
echo "  ✓ ok"

# ── pre-flight: can the container actually reach the local LLM? ──────────────
# localhost:8123 in a settings file is the classic mistake: inside the
# container, localhost is the container itself. Set SKIP_LLM_CHECK=1 to bypass
# if you are pointing OpenHands at a remote/cloud model instead.
if [ "${SKIP_LLM_CHECK:-0}" != 1 ]; then
  echo "• pre-flight: llama-server reachable at $LLM_HOSTNAME:$LLM_PORT"
  LLM_REACHED=0
  if docker run --rm "${FLAGS[@]}" --entrypoint curl "$IMAGE" \
       -sf -o /dev/null --max-time 5 "http://$LLM_HOSTNAME:$LLM_PORT/health" 2>/dev/null; then
    LLM_REACHED=1
  elif docker run --rm "${FLAGS[@]}" --entrypoint python3 "$IMAGE" -c \
       'import socket,sys; s=socket.socket(); s.settimeout(5); sys.exit(s.connect_ex((sys.argv[1], int(sys.argv[2]))) == 0)' \
       "$LLM_HOSTNAME" "$LLM_PORT" 2>/dev/null; then
    LLM_REACHED=1
  fi
  if [ "$LLM_REACHED" != 1 ]; then
    echo "✗ the container cannot reach http://$LLM_HOSTNAME:$LLM_PORT" >&2
    echo "  • is llama-server running on the host, on port $LLM_PORT?" >&2
    if [ "$HOST_OS" = macos ]; then
      echo "  • Docker Desktop proxies host.docker.internal to the host loopback," >&2
      echo "    so a llama-server bound to 127.0.0.1 on the Mac IS reachable." >&2
      echo "  • if you use Colima: it does not proxy to macOS loopback — bind" >&2
      echo "    llama-server to 0.0.0.0 and keep --add-host in FLAGS." >&2
    else
      echo "  • on native Linux a 127.0.0.1-bound server is NOT reachable from a" >&2
      echo "    container; bind llama-server to 0.0.0.0 or the bridge address." >&2
    fi
    exit 1
  fi
  echo "  ✓ ok"
fi

# ── run ──────────────────────────────────────────────────────────────────────
printf '\n  OpenHands → http://%s:%s/canvas\n  home      → %s\n  projects  → %s\n  llm       → http://%s:%s/v1\n\n' \
  "$BIND_ADDR" "$HOST_PORT" "$OH_HOME" "$PROJECTS_DIR" "$LLM_HOSTNAME" "$LLM_PORT"

export LOCAL_BACKEND_API_KEY='some-long-random-secret-that-is-the-api-key'

exec docker run -d --rm \
  --name "$CONTAINER_NAME" \
  -p "${BIND_ADDR}:${HOST_PORT}:8000" \
  -e LOCAL_BACKEND_API_KEY \
  "${FLAGS[@]}" \
  "$IMAGE"