#!/usr/bin/env bash
# run.sh — Open WebUI on a shared machine (Linux) or an Apple silicon Mac.
# A self-hosted chat front end: a pure UI that talks to any OpenAI-compatible
# API. No chmod, no chown, no root, nothing written outside Docker — the app's
# data lives in a Docker named volume (see the README to back it up or remove it).
set -euo pipefail

# ── config ───────────────────────────────────────────────────────────────────
# The :slim image drops the bundled embedding model on purpose: a simple chat
# works out of the box, whereas RAG / web search / document analysis would need
# an embeddings endpoint. That is exactly the lightweight UI this folder targets.
IMAGE="${OPENWEBUI_IMAGE:-ghcr.io/open-webui/open-webui:slim}"
HOST_PORT="${OPENWEBUI_PORT:-8872}"
BIND_ADDR="${OPENWEBUI_BIND:-127.0.0.1}"

# Docker named volume (or host path) holding accounts, chats, settings and
# uploads. Stopping the container does NOT touch it; remove it on purpose to
# start over. `docker volume inspect open-webui` shows where it lives.
DATA_VOLUME="${OPENWEBUI_DATA:-open-webui}"

# Local llama-server (see llm/*/run.sh), reached from the container as
# host.docker.internal. Override the URL/key to point anywhere OpenAI-compatible
# (OpenRouter, Ollama, LiteLLM) instead; then pass SKIP_LLM_CHECK=1 below.
LLM_PORT="${LLM_PORT:-8123}"
LLM_BASE_URL="${OPENAI_API_BASE_URL:-http://host.docker.internal:$LLM_PORT/v1}"
LLM_API_KEY="${OPENAI_API_KEY:-local}"

CONTAINER_NAME="openwebui-${USER:-$(id -un)}"

case "$(uname -s)" in
  Darwin) HOST_OS=macos ;;
  Linux)  HOST_OS=linux ;;
  *)      HOST_OS=unknown ;;
esac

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

# ── flags shared by the pre-flight check and the real run ────────────────────
# OPENAI_API_BASE_URL / OPENAI_API_KEY wire the UI to the OpenAI-compatible
# backend. The three DO_NOT_TRACK flags keep this self-hosted instance out of
# telemetry, consistent with the rest of the repository.
FLAGS=(
  -v "$DATA_VOLUME:/app/backend/data"
  -e "OPENAI_API_BASE_URL=$LLM_BASE_URL"
  -e "OPENAI_API_KEY=$LLM_API_KEY"
  -e ENABLE_OPENAI_API=True
  -e ANONYMIZED_TELEMETRY=False
  -e SCARF_NO_ANALYTICS=True
  -e DO_NOT_TRACK=True
)

# host.docker.internal is built into Docker Desktop and proxied to the host's
# loopback. Native Linux has no such name, so map it to the bridge gateway
# there. NOT done on macOS: an /etc/hosts entry would shadow Desktop's own
# mapping (which points at the loopback proxy) with the VM's gateway address.
if [ "$HOST_OS" != macos ]; then
  FLAGS+=(--add-host host.docker.internal:host-gateway)
fi

# ── pre-flight: can the container actually reach the OpenAI-compatible API? ──
# The UI talks to the backend from *inside* the container, so 127.0.0.1 in the
# URL means the container itself, not your machine. We parse the URL and try a
# TCP connect; set SKIP_LLM_CHECK=1 to bypass when pointing at a remote API.
if [ "${SKIP_LLM_CHECK:-0}" != 1 ]; then
  echo "• pre-flight: OpenAI-compatible endpoint reachable at $LLM_BASE_URL"
  if docker run --rm "${FLAGS[@]}" --entrypoint python3 "$IMAGE" -c \
       'import socket, sys, urllib.parse; u = urllib.parse.urlsplit(sys.argv[1]); p = u.port or (443 if u.scheme == "https" else 80); socket.create_connection((u.hostname, p), timeout=5).close()' \
       "$LLM_BASE_URL" 2>/dev/null; then
    echo "  ✓ ok"
  else
    echo "✗ the container cannot reach $LLM_BASE_URL" >&2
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
    echo "  • for a remote API (OpenRouter, Ollama, LiteLLM), set" >&2
    echo "    SKIP_LLM_CHECK=1 to skip this check." >&2
    exit 1
  fi
fi

# ── run ──────────────────────────────────────────────────────────────────────
printf '\n  Open WebUI → http://%s:%s\n  data       → volume %s (docker volume inspect %s)\n  model      → %s\n\n' \
  "$BIND_ADDR" "$HOST_PORT" "$DATA_VOLUME" "$DATA_VOLUME" "$LLM_BASE_URL"

exec docker run -d --rm \
  --name "$CONTAINER_NAME" \
  -p "${BIND_ADDR}:${HOST_PORT}:8080" \
  "${FLAGS[@]}" \
  "$IMAGE"
