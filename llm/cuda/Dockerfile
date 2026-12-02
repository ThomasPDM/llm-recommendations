# llm/cuda/Dockerfile
# One image per CUDA major, selected at build time (see cuda in llm/config.yaml).
# No NVIDIA driver — it is injected at runtime. llama.cpp is compiled into the
# image. The model is NOT baked in: llm/cuda/run.sh mounts it from ./build/models,
# so later runs work offline and nothing needs a rebuild.
ARG DEBIAN_RELEASE=13
FROM debian:${DEBIAN_RELEASE}-slim

ARG DEBIAN_RELEASE
ARG CUDA_MM=13-2
ARG DEBIAN_FRONTEND=noninteractive
ARG CMAKE_CUDA_ARCHITECTURES=75;80;86;89;90;120
ARG BUILD_JOBS=4

# --- 1. Base build tooling. The base gcc must be inside the toolkit's supported
#        range: Debian 11 ships gcc 10 (CUDA 11.8), Debian 12 gcc 12 (CUDA 12.4),
#        Debian 13 gcc 14 (CUDA 13.2). ---
RUN apt-get update && apt-get install -y --no-install-recommends \
      ca-certificates curl gnupg2 \
      build-essential git cmake ninja-build pkg-config \
      libcurl4-openssl-dev \
      vim less procps \
    && rm -rf /var/lib/apt/lists/*

# --- 2. NVIDIA's CUDA apt repo matching the base image's Debian release ---
RUN curl -fsSL -o /tmp/cuda-keyring.deb \
      https://developer.download.nvidia.com/compute/cuda/repos/debian${DEBIAN_RELEASE}/x86_64/cuda-keyring_1.1-1_all.deb \
    && dpkg -i /tmp/cuda-keyring.deb \
    && rm /tmp/cuda-keyring.deb \
    && apt-get update

# --- 3. The toolkit. NOTE: "cuda-toolkit-*", never the bare "cuda" metapackage,
#        which would try to drag in a driver. ---
RUN apt-get install -y --no-install-recommends cuda-toolkit-${CUDA_MM} \
    && rm -rf /var/lib/apt/lists/*

# --- 4. Environment, mirroring the official nvidia/cuda images ---
ENV PATH=/usr/local/cuda/bin:${PATH} \
    LD_LIBRARY_PATH=/usr/local/cuda/lib64 \
    LIBRARY_PATH=/usr/local/cuda/lib64/stubs \
    CUDACXX=/usr/local/cuda/bin/nvcc \
    NVIDIA_VISIBLE_DEVICES=all \
    NVIDIA_DRIVER_CAPABILITIES=compute,utility

# --- 5. Python + Hugging Face CLI, in an isolated venv (PEP 668 safe).
#        run.sh uses it to fetch the model into the mounted ./build/models. ---
RUN apt-get update && apt-get install -y --no-install-recommends \
      python3 python3-venv \
    && rm -rf /var/lib/apt/lists/*

ENV VIRTUAL_ENV=/opt/hf-venv
RUN python3 -m venv "${VIRTUAL_ENV}"
ENV PATH="${VIRTUAL_ENV}/bin:${PATH}"

RUN pip install --no-cache-dir --upgrade pip && \
    pip install --no-cache-dir --upgrade "huggingface_hub"

WORKDIR /workspace

RUN git clone https://github.com/PrismML-Eng/llama.cpp

WORKDIR /workspace/llama.cpp

# CMAKE_CUDA_ARCHITECTURES defaults to a broad set so the same image runs on
# different GPUs without a rebuild. Override it at build time if you want.
# BUILD_JOBS caps the parallel compile: each nvcc process can use 1-2 GB, so
# using every core can exhaust RAM on smaller machines. Raise it if you have
# memory to spare, e.g. --build-arg BUILD_JOBS=$(nproc).
RUN cmake -B build \
      -DGGML_CUDA=ON \
      -DCMAKE_CUDA_ARCHITECTURES="${CMAKE_CUDA_ARCHITECTURES}" \
    && cmake --build build -j"${BUILD_JOBS}"

# --- 6. Serve whatever run.sh appends. ENTRYPOINT (not CMD) so the arguments
#        passed after `docker run image …` go to llama-server. No model and no
#        context/port defaults are baked in: those are runtime parameters. ---
EXPOSE 8123
ENV GGML_CUDA_BATCH_INVARIANT=1
ENTRYPOINT ["/workspace/llama.cpp/build/bin/llama-server"]
