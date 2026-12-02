# llm/cpu/Dockerfile
# Debian 13 (trixie) + llama.cpp compiled for CPU. The model is NOT baked in:
# llm/cpu/run.sh mounts it from ./build/models, so later runs work offline and
# nothing needs a rebuild. Uses OpenBLAS to speed up the math.
FROM debian:13-slim

ARG DEBIAN_FRONTEND=noninteractive

RUN apt-get update && apt-get install -y --no-install-recommends \
      ca-certificates curl \
      build-essential git cmake ninja-build pkg-config \
      libcurl4-openssl-dev \
      libopenblas-dev \
      python3 python3-venv \
      vim less procps \
    && rm -rf /var/lib/apt/lists/*

# Python + Hugging Face CLI, in an isolated venv (PEP 668 safe).
# run.sh uses it to fetch the model into the mounted ./build/models.
ENV VIRTUAL_ENV=/opt/hf-venv
RUN python3 -m venv "${VIRTUAL_ENV}"
ENV PATH="${VIRTUAL_ENV}/bin:${PATH}"

RUN pip install --no-cache-dir --upgrade pip && \
    pip install --no-cache-dir --upgrade "huggingface_hub"

WORKDIR /workspace

RUN git clone https://github.com/PrismML-Eng/llama.cpp

WORKDIR /workspace/llama.cpp

RUN cmake -B build \
      -DGGML_CUDA=OFF \
      -DGGML_METAL=OFF \
      -DGGML_BLAS=ON \
      -DGGML_BLAS_VENDOR=OpenBLAS \
    && cmake --build build -j

# ENTRYPOINT (not CMD) so the arguments passed after `docker run image …` go to
# llama-server. No model and no context/port defaults are baked in: those are
# runtime parameters.
EXPOSE 8123
ENTRYPOINT ["/workspace/llama.cpp/build/bin/llama-server"]
