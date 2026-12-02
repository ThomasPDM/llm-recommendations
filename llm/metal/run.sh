#!/usr/bin/env bash
# llm/metal/run.sh
# Native macOS Apple Silicon + Metal
# PrismML llama.cpp + a PrismML "Ternary Bonsai" GGUF model (default: 9B)
#
# Usage:
#   ./llm/metal/run.sh
#   ./llm/metal/run.sh -u
#   ./llm/metal/run.sh -p 8123 -c 98304 -t 8
#   ./llm/metal/run.sh -M 27b
#   ./llm/metal/run.sh -M 27b -c 98304 -q f16 -s
#   ./llm/metal/run.sh -l
#
# Default port, context, model and KV cache come from llm/config.yaml; flags
# override. -s enables MTP speculative decoding on a model with a draft head.

set -Eeuo pipefail

# ============================================================
# CONFIGURATION
# ============================================================

# Directory containing this script
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"

# Shared config loader (reads llm/config.yaml, resolves model presets)
source "${SCRIPT_DIR}/../lib.sh"

# All generated and downloaded files
ROOT="${SCRIPT_DIR}/build"

REPO="${ROOT}/llama.cpp"
MODEL_DIR="${ROOT}/models"
CACHE_DIR="${ROOT}/cache"
HF_CACHE="${CACHE_DIR}/huggingface"

MODEL_SPEC="$(config_get default_model)"

REPO_URL="https://github.com/PrismML-Eng/llama.cpp"
REPO_BRANCH="prism"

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
GPU_LAYERS=99

UPDATE=0
MODEL_OVERRIDE=""
MODEL_MTP=""
MODEL_SPEC_GIVEN=0
LIST_MODELS=0

MTP=0
if [[ "$(config_get server.mtp)" == "true" ]]; then
    MTP=1
fi

LOG_DIR="${ROOT}/logs"
LOG_FILE="${LOG_DIR}/bonsai-llm.out"

VENV="${ROOT}/hf-venv"
HF="${VENV}/bin/hf"

# ============================================================
# ARGUMENTS
# ============================================================

usage() {
    cat <<EOF
Usage: $0 [-u] [-p PORT] [-M MODEL] [-m MODEL_PATH] [-t THREADS] [-c CONTEXT] [-q KV] [-s]

Options:
  -u              Force updates of downloaded components
  -p PORT         HTTP server port (default: from llm/config.yaml)
  -M MODEL        Model preset (see -l) or owner/repo:file.gguf
  -m MODEL_PATH   Custom GGUF model path (local file), instead of -M
  -t THREADS      CPU threads
  -c CONTEXT      Context size (default: from llm/config.yaml)
  -q KV           KV cache type: q8 (default) or f16
  -s              Enable MTP speculative decoding (needs a preset with a draft head)
  -l              List the available model presets
  -h              Display this help

Examples:
  $0
  $0 -u
  $0 -p 8123 -c 98304 -t 8
  $0 -M 27b
  $0 -M 27b -c 98304 -q f16 -s
  $0 -l
EOF
    exit 0
}

while getopts "hulp:M:m:t:c:q:s" opt; do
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

mkdir -p \
    "$ROOT" \
    "$MODEL_DIR" \
    "$CACHE_DIR" \
    "$HF_CACHE" \
    "$LOG_DIR"

export HF_HOME="$HF_CACHE"
export HF_HUB_CACHE="${HF_CACHE}/hub"

# ============================================================
# PLATFORM CHECK
# ============================================================

if [[ "$(uname -s)" != "Darwin" ]]; then
    echo "ERROR: This script requires macOS."
    exit 1
fi

ARCH="$(uname -m)"

if [[ "$ARCH" != "arm64" ]]; then
    echo "ERROR: Apple Silicon required."
    exit 1
fi

echo "=========================================="
echo " Bonsai 2 - Native macOS Metal"
echo "=========================================="

echo "Architecture: $ARCH"
echo "macOS: $(sw_vers -productVersion)"
echo "CPU cores: $(sysctl -n hw.ncpu)"
echo "RAM: $(( $(sysctl -n hw.memsize) / 1073741824 )) GiB"
echo "Root: $ROOT"
echo "Update mode: $UPDATE"

# ============================================================
# DEPENDENCIES
# ============================================================

install_dependency() {
    local command_name="$1"
    local brew_package="$2"

    if ! command -v "$command_name" >/dev/null 2>&1; then

        if [[ "$UPDATE" -eq 0 && -d "$ROOT/.initialized" ]]; then
            echo "ERROR: Missing dependency: $command_name"
            echo "Install it manually or run with -u."
            exit 1
        fi

        echo "Installing $brew_package..."
        brew install "$brew_package"
    fi
}

if ! command -v brew >/dev/null 2>&1; then
    echo "ERROR: Homebrew is required."
    echo "Install it from https://brew.sh/"
    exit 1
fi

install_dependency cmake cmake
install_dependency git git
install_dependency python3 python

# ============================================================
# PYTHON / HUGGING FACE CLI
# ============================================================

if [[ ! -x "${VENV}/bin/python3" ]]; then

    echo "Creating Python virtual environment..."

    python3 -m venv "$VENV"

    "${VENV}/bin/pip" install --upgrade pip

    "${VENV}/bin/pip" install huggingface_hub

elif [[ "$UPDATE" -eq 1 ]]; then

    echo "Updating Hugging Face CLI..."

    "${VENV}/bin/pip" install --upgrade pip huggingface_hub

else

    echo "Using existing Python environment."
    echo "Python updates skipped."

fi

if [[ ! -x "$HF" ]]; then
    echo "ERROR: Hugging Face CLI not found."
    exit 1
fi

# ============================================================
# LLAMA.CPP - PRISMML FORK
# ============================================================

if [[ ! -d "$REPO/.git" ]]; then

    echo "PrismML llama.cpp not found."
    echo "Cloning repository..."

    git clone \
        --branch "$REPO_BRANCH" \
        "$REPO_URL" \
        "$REPO"

elif [[ "$UPDATE" -eq 1 ]]; then

    echo "Updating PrismML llama.cpp..."

    git -C "$REPO" fetch origin

    git -C "$REPO" checkout "$REPO_BRANCH"

    git -C "$REPO" pull --ff-only origin "$REPO_BRANCH"

else

    echo "Using local PrismML llama.cpp."
    echo "Git updates skipped."

fi

# ============================================================
# BUILD WITH METAL
# ============================================================

echo "=========================================="
echo " Checking llama.cpp build"
echo "=========================================="

SERVER="${REPO}/build/bin/llama-server"

NEED_BUILD=0

if [[ ! -x "$SERVER" ]]; then
    NEED_BUILD=1
fi

if [[ "$UPDATE" -eq 1 ]]; then
    NEED_BUILD=1
fi

if [[ "$NEED_BUILD" -eq 1 ]]; then

    echo "Building llama.cpp with Metal..."

    cmake -S "$REPO" -B "$REPO/build" \
        -DCMAKE_BUILD_TYPE=Release \
        -DGGML_METAL=ON \
        -DGGML_CUDA=OFF \
        -DLLAMA_CURL=ON

    cmake --build "$REPO/build" \
        --config Release \
        -j "$(sysctl -n hw.ncpu)"

else

    echo "Existing llama-server found."
    echo "Compilation skipped."

fi

if [[ ! -x "$SERVER" ]]; then
    echo "ERROR: llama-server was not built."
    exit 1
fi

# ============================================================
# MODEL DOWNLOAD
# ============================================================

if [[ -n "$MODEL_OVERRIDE" ]]; then

    MODEL_PATH="$MODEL_OVERRIDE"

    if [[ ! -f "$MODEL_PATH" ]]; then
        echo "ERROR: Custom model does not exist:"
        echo "$MODEL_PATH"
        exit 1
    fi

    echo "Using custom model:"
    echo "$MODEL_PATH"

else

    model_resolve "$MODEL_SPEC"

    MODEL_PATH="${MODEL_DIR}/${MODEL_FILE}"

    if [[ ! -f "$MODEL_PATH" ]]; then

        echo "Model not found locally."
        echo "Downloading ${MODEL_FILE} from ${MODEL_REPO}..."

        "$HF" download \
            "$MODEL_REPO" \
            "$MODEL_FILE" \
            --local-dir "$MODEL_DIR"

    elif [[ "$UPDATE" -eq 1 ]]; then

        echo "Updating ${MODEL_FILE} from ${MODEL_REPO}..."

        "$HF" download \
            "$MODEL_REPO" \
            "$MODEL_FILE" \
            --local-dir "$MODEL_DIR" \
            --force-download

    else

        echo "Using local model:"
        echo "$MODEL_PATH"
        echo "Model download skipped."

    fi

    if [[ ! -f "$MODEL_PATH" ]]; then
        echo "ERROR: Model file not found:"
        echo "$MODEL_PATH"
        exit 1
    fi

fi

# ============================================================
# PORT CHECK
# ============================================================

if lsof -nP -iTCP:"$PORT" -sTCP:LISTEN >/dev/null 2>&1; then
    echo "ERROR: Port $PORT is already occupied."
    exit 1
fi

# ============================================================
# CPU THREADS
# ============================================================

THREAD_ARGS=()

if [[ -n "$THREADS" ]]; then
    THREAD_ARGS+=(-t "$THREADS")
fi

# ============================================================
# INSTALLATION MARKER
# ============================================================

touch "$ROOT/.initialized"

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
    MTP_N_MAX="$(config_get mtp.metal.draft_n_max)"
    MTP_P_MIN="$(config_get mtp.metal.draft_p_min)"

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

echo "=========================================="
echo " Starting Bonsai 2"
echo "=========================================="

echo "Model: $MODEL_PATH"
echo "Backend: Metal"
echo "GPU layers: $GPU_LAYERS"
echo "Context: $CONTEXT"
echo "Cache KV: $CACHE_TYPE_K"
if [ "$MTP" -eq 1 ]; then
    echo "MTP: on"
else
    echo "MTP: off"
fi
echo "Parallel: $PARALLEL"
echo "Port: $PORT"
echo "Log: $LOG_FILE"

echo "=========================================="

exec "$SERVER" \
    -m "$MODEL_PATH" \
    -ngl "$GPU_LAYERS" \
    --flash-attn "$FLASH_ATTN" \
    -c "$CONTEXT" \
    ${THREADS:+-t "$THREADS"} \
    --cache-type-k "$CACHE_TYPE_K" \
    --cache-type-v "$CACHE_TYPE_V" \
    "${MTP_ARGS[@]}" \
    --parallel "$PARALLEL" \
    --host "$HOST" \
    --port "$PORT" \
    --jinja \
    --alias "$ALIAS" \
    --sleep-idle-seconds "$SLEEP_IDLE_SECONDS" \
    --metrics
