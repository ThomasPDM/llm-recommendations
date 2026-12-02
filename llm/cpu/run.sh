#!/usr/bin/env bash
# llm/cpu/run.sh
# CPU-only via a Debian 13 container. llama.cpp is compiled into the image
# (llm/cpu/Dockerfile); the model lives in ./build/models so later runs are
# offline. Context, threads and port are passed at run time, so changing them
# never rebuilds anything.
#
# Usage:
#   ./llm/cpu/run.sh
#   ./llm/cpu/run.sh -u
#   ./llm/cpu/run.sh -p 8123 -c 65536 -t 8
#   ./llm/cpu/run.sh -M 4b
#   ./llm/cpu/run.sh -M 4b -c 32768 -q q8 -s
#   ./llm/cpu/run.sh -m /host/path/to/model.gguf
#
# Default port, context, model and KV cache come from llm/config.yaml; flags
# override. -s enables MTP speculative decoding on a model with a draft head.

set -Eeuo pipefail

# ============================================================
# CONFIGURATION
# ============================================================

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"

# Shared config loader (reads llm/config.yaml, resolves model presets)
source "${SCRIPT_DIR}/../lib.sh"

ROOT="${SCRIPT_DIR}/build"
MODEL_DIR="${ROOT}/models"
LOG_DIR="${ROOT}/logs"
LOG_FILE="${LOG_DIR}/bonsai-llm.out"

MODEL_SPEC="$(config_get default_model)"

IMAGE="bonsai-cpu:13"
CONTAINER_NAME="bonsai-llm-cpu"
CONTAINER_PORT=8123

PORT="$(config_get server.port)"
CONTEXT="$(config_get server.context)"
THREADS="$(config_get server.threads)"
PARALLEL="$(config_get server.parallel)"
HOST="$(config_get server.host)"
ALIAS="$(config_get server.alias)"
FLASH_ATTN="$(config_get server.flash_attn)"
CACHE_TYPE_K="$(config_get server.cache_type_k)"
CACHE_TYPE_V="$(config_get server.cache_type_v)"
SLEEP_IDLE_SECONDS="$(config_get server.sleep_idle_seconds)"

UPDATE=0
MODEL_OVERRIDE=""
MODEL_MTP=""
MODEL_SPEC_GIVEN=0
LIST_MODELS=0

MTP=0
if [[ "$(config_get server.mtp)" == "true" ]]; then
    MTP=1
fi

# ============================================================
# ARGUMENTS
# ============================================================

usage() {
    cat <<EOF
Usage: $0 [-u] [-p PORT] [-M MODEL] [-m MODEL_PATH] [-t THREADS] [-c CONTEXT] [-q KV] [-s]

Options:
  -u              Rebuild the image and update the downloaded model
  -p PORT         HTTP server port (default: from llm/config.yaml)
  -M MODEL        Model preset (see -l) or owner/repo:file.gguf
  -m MODEL_PATH   Custom GGUF model path on the host, instead of -M
  -t THREADS      CPU threads (default: let llama.cpp decide)
  -c CONTEXT      Context size (default: from llm/config.yaml)
  -q KV           KV cache type: q8 (default) or f16
  -s              Enable MTP speculative decoding (needs a preset with a draft head)
  -l              List the available model presets
  -h              Display this help

Examples:
  $0
  $0 -u
  $0 -p 8123 -c 65536 -t 8
  $0 -M 4b
  $0 -M 4b -c 32768 -q q8 -s
  $0 -l
EOF
    exit 0
}

while getopts "hup:M:m:t:c:lq:s" opt; do
    case "$opt" in
        h) usage ;;
        u) UPDATE=1 ;;
        p) PORT="$OPTARG" ;;
        M) MODEL_SPEC="$OPTARG"; MODEL_SPEC_GIVEN=1 ;;
        m) MODEL_OVERRIDE="$OPTARG" ;;
        t) THREADS="$OPTARG" ;;
        c) CONTEXT="$OPTARG" ;;
        q) case "$OPTARG" in
               q8|q8_0) CACHE_TYPE_K="q8_0"; CACHE_TYPE_V="q8_0" ;;
               f16)     CACHE_TYPE_K="f16"; CACHE_TYPE_V="f16" ;;
               *) echo "ERROR: -q must be q8 or f16."; exit 1 ;;
           esac ;;
        s) MTP=1 ;;
        l) LIST_MODELS=1 ;;
        *) usage ;;
    esac
done

if [[ "$LIST_MODELS" -eq 1 ]]; then
    echo "Available model presets:"
    model_list
    exit 0
fi

if [[ -n "$MODEL_OVERRIDE" && "$MODEL_SPEC_GIVEN" -eq 1 ]]; then
    echo "ERROR: -m and -M cannot be used together."
    exit 1
fi

# ============================================================
# DIRECTORY INITIALIZATION
# ============================================================

mkdir -p "$ROOT" "$MODEL_DIR" "$LOG_DIR"

echo "=========================================="
echo " Bonsai 2 - CPU container"
echo "=========================================="

# ============================================================
# Docker
# ============================================================

if ! command -v docker >/dev/null 2>&1; then
    echo "ERROR: Docker is required."
    exit 1
fi

if ! docker info >/dev/null 2>&1; then
    echo "ERROR: the Docker daemon is not responding."
    exit 1
fi

echo "Root: $ROOT"
echo "Image: $IMAGE"
echo "Update mode: $UPDATE"

# ============================================================
# IMAGE
# ============================================================

NEED_BUILD=0

if ! docker image inspect "$IMAGE" >/dev/null 2>&1; then
    NEED_BUILD=1
fi

if [ "$UPDATE" -eq 1 ]; then
    NEED_BUILD=1
fi

if [ "$NEED_BUILD" -eq 1 ]; then

    echo "Building $IMAGE..."

    docker build -t "$IMAGE" "$SCRIPT_DIR"

else

    echo "Using existing image $IMAGE."
    echo "Image build skipped."

fi

# ============================================================
# MODEL
# ============================================================

MOUNT_ARGS=()
MODEL_CONTAINER=""

if [ -n "$MODEL_OVERRIDE" ]; then

    if [ ! -f "$MODEL_OVERRIDE" ]; then
        echo "ERROR: Custom model does not exist:"
        echo "$MODEL_OVERRIDE"
        exit 1
    fi

    MODEL_DIR_OVERRIDE="$(cd -- "$(dirname -- "$MODEL_OVERRIDE")" && pwd)"
    MODEL_FILE_OVERRIDE="$(basename -- "$MODEL_OVERRIDE")"
    MOUNT_ARGS=(-v "${MODEL_DIR_OVERRIDE}:/models")
    MODEL_CONTAINER="/models/${MODEL_FILE_OVERRIDE}"

    echo "Using custom model:"
    echo "$MODEL_OVERRIDE"

else

    model_resolve "$MODEL_SPEC"

    MODEL_PATH="${MODEL_DIR}/${MODEL_FILE}"
    MOUNT_ARGS=(-v "${MODEL_DIR}:/models")
    MODEL_CONTAINER="/models/${MODEL_FILE}"

    if [ ! -f "$MODEL_PATH" ]; then

        echo "Model not found locally."
        echo "Downloading ${MODEL_FILE} from ${MODEL_REPO}..."

        docker run --rm \
            --entrypoint hf \
            -v "${MODEL_DIR}:/models" \
            "$IMAGE" \
            download "$MODEL_REPO" "$MODEL_FILE" --local-dir /models

    elif [ "$UPDATE" -eq 1 ]; then

        echo "Updating ${MODEL_FILE} from ${MODEL_REPO}..."

        docker run --rm \
            --entrypoint hf \
            -v "${MODEL_DIR}:/models" \
            "$IMAGE" \
            download "$MODEL_REPO" "$MODEL_FILE" --local-dir /models --force-download

    else

        echo "Using local model:"
        echo "$MODEL_PATH"
        echo "Model download skipped."

    fi

    if [ ! -f "$MODEL_PATH" ]; then
        echo "ERROR: Model file not found:"
        echo "$MODEL_PATH"
        exit 1
    fi

fi

# ============================================================
# ALREADY RUNNING / PORT CHECK
# ============================================================

if docker ps --filter "name=^${CONTAINER_NAME}$" --filter "status=running" \
       --format '{{.Names}}' | grep -q .; then
    echo "ERROR: container $CONTAINER_NAME is already running."
    echo "Stop it with: docker stop $CONTAINER_NAME"
    exit 1
fi

if command -v ss >/dev/null 2>&1; then
    if ss -tuln | grep -q ":$PORT "; then
        echo "ERROR: port $PORT is already in use"
        exit 1
    fi
elif command -v lsof >/dev/null 2>&1; then
    if lsof -nP -iTCP:"$PORT" -sTCP:LISTEN >/dev/null 2>&1; then
        echo "ERROR: port $PORT is already in use"
        exit 1
    fi
else
    echo "WARNING: neither ss nor lsof found; skipping port check"
fi

# ============================================================
# SPECULATIVE DECODING (MTP)
# ============================================================

MTP_ARGS=()

if [ "$MTP" -eq 1 ]; then

    if [ -z "$MODEL_MTP" ] && [ -z "$MODEL_OVERRIDE" ]; then
        echo "ERROR: -s needs a model with an MTP draft head."
        echo "Presets with MTP are marked in: $0 -l"
        exit 1
    fi

    if [ -n "$MODEL_OVERRIDE" ]; then
        echo "WARNING: -s with a custom model: cannot check for an MTP head."
    fi

    MTP_N_MIN="$(config_get mtp.draft_n_min)"
    MTP_N_MAX="$(config_get mtp.cpu.draft_n_max)"
    MTP_P_MIN="$(config_get mtp.cpu.draft_p_min)"

    MTP_ARGS=(
        --spec-type draft-mtp
        --spec-draft-n-min "$MTP_N_MIN"
        --spec-draft-n-max "$MTP_N_MAX"
        --spec-draft-p-min "$MTP_P_MIN"
    )

fi

# ============================================================
# START SERVER
# ============================================================

THREAD_ARGS=()
if [ -n "$THREADS" ]; then
    THREAD_ARGS=(-t "$THREADS")
fi

echo "=========================================="
echo " Starting Bonsai 2"
echo "=========================================="

echo "Model: $MODEL_CONTAINER"
echo "Backend: CPU"
echo "Context: $CONTEXT"
echo "Cache KV: $CACHE_TYPE_K"
if [ "$MTP" -eq 1 ]; then
    echo "MTP: on"
else
    echo "MTP: off"
fi
echo "Port: $PORT"
echo "Log: $LOG_FILE"

echo "=========================================="

docker run -d --rm \
    --name "$CONTAINER_NAME" \
    -p "$PORT:$CONTAINER_PORT" \
    "${MOUNT_ARGS[@]}" \
    "$IMAGE" \
    -m "$MODEL_CONTAINER" \
    --flash-attn "$FLASH_ATTN" \
    -c "$CONTEXT" \
    "${THREAD_ARGS[@]}" \
    --cache-type-k "$CACHE_TYPE_K" \
    --cache-type-v "$CACHE_TYPE_V" \
    "${MTP_ARGS[@]}" \
    --parallel "$PARALLEL" \
    --host "$HOST" \
    --port "$CONTAINER_PORT" \
    --jinja \
    --alias "$ALIAS" \
    --sleep-idle-seconds "$SLEEP_IDLE_SECONDS" \
    --metrics \
    >/dev/null

nohup docker logs -f "$CONTAINER_NAME" >"$LOG_FILE" 2>&1 &

echo -n "Waiting for llama-server on port $PORT"
OK=0
for i in $(seq 1 90); do
    if curl -s --max-time 2 -o /dev/null "http://127.0.0.1:$PORT/health" 2>/dev/null; then
        echo " OK"
        OK=1
        break
    fi
    if ! docker ps --filter "name=^${CONTAINER_NAME}$" --filter "status=running" \
         --format '{{.Names}}' | grep -q .; then
        echo " FAILED (container exited — see $LOG_FILE)"
        tail -n 20 "$LOG_FILE"
        exit 1
    fi
    printf '.'
    sleep 2
done

if [ "$OK" != 1 ]; then
    echo " TIMEOUT after ~180s (check $LOG_FILE)"
    exit 1
fi

echo "Server is up:  http://127.0.0.1:$PORT  (health: $(curl -s "http://127.0.0.1:$PORT/health"))"
echo "Stop it with:  docker stop $CONTAINER_NAME"
echo "Follow logs:   tail -f $LOG_FILE"
