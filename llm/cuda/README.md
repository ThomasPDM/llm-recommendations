[Version française](fr-README.md)

# LLM on NVIDIA GPU (CUDA, Debian container)

This folder runs the model with **CUDA** GPU acceleration, in a Debian container. It is the backend to use on a Linux machine with an NVIDIA GPU, or under Windows via **WSL2** + Docker Desktop. For the overview of the models and the shared settings, see `llm/README.md`.

## Requirements

- Docker running.
- An NVIDIA GPU and the **NVIDIA Container Toolkit** installed (for `--gpus`).
- A recent enough NVIDIA driver: the CUDA version chosen with `-C` sets the minimum driver (see "CUDA versions" below).
- Under Windows: **WSL2** (Ubuntu) with Docker Desktop and GPU support enabled.
- An internet connection for the **first** launch (building the image and downloading the model).

The `bonsai-cuda:<version>` image contains Debian, the CUDA toolkit and an already-compiled `llama.cpp`. The NVIDIA driver is **not** in the image: it is provided by the host at run time. The **model is not** in the image either: it is downloaded once into `llm/cuda/build/models/`, then reused offline.

## CUDA versions

The `-C` option (mandatory) chooses the CUDA major version, hence the base image, the toolkit and the compiled architectures. Take the most recent one your driver accepts:

| `-C` | Toolkit | Minimum driver | GPUs covered |
| --- | --- | --- | --- |
| `11` | CUDA 11.8 | ≥ 520 | Pascal, Volta, Turing, Ampere, Ada, Hopper |
| `12` | CUDA 12.4 | ≥ 550 | Turing, Ampere, Ada, Hopper |
| `13` | CUDA 13.2 | ≥ 580 | Turing, Ampere, Ada, Hopper, Blackwell |

NVIDIA drivers are backward compatible: an old image runs on a newer driver, so the `11` image also works on drivers 12 and 13. The `13` image is recommended for **Blackwell** GPUs (RTX 50 series). Each version gives a distinct image (`bonsai-cuda:11.8`, `12.4`, `13.2`), built once then reused.

The "CUDA Version" number displayed by `nvidia-smi` is the **maximum** CUDA supported by the driver, not the installed toolkit: that is the number that matters for choosing `-C`.

Only version `13` has been built and tested so far; versions `11` and `12` are **not yet validated** on hardware.

## Getting started

```bash
bash llm/cuda/run.sh -C 13
```

1. It builds the image of the chosen version if it is missing.
2. It downloads the model into `build/models/` (through the image, so no Python needed on the host).
3. It checks that the port is free.
4. It starts `llama-server` in a detached container and waits for `/health` to respond.

Everything is stored in the `llm/cuda/build/` folder created next to this script; subsequent launches are therefore **offline**.

**Disk space.** The Docker image weighs about **15 GB** for CUDA 13.2 (less for 11.8), plus the model in `build/models/`: plan for **~15 to 23 GB** depending on the model. If you build several CUDA versions, each has its own image. The build can also leave a **build cache** of about twenty GB; free it with `docker builder prune`.

## Recommended configuration by memory

The model (`-M`), the context (`-c`) and the KV cache (`-q`) are chosen according to the **GPU memory (VRAM)**, since the model is fully offloaded there (`-ngl 999`). The table starts from the **total memory** of the machine; if you have a **dedicated GPU**, compare the **Effective memory** column to your VRAM instead.

| Total memory | Model | Context | KV cache | MTP (optional) | Effective memory (GB) |
| --- | --- | ---: | --- | --- | --- |
| < 4 GB | 2b | 32768 | q8_0 | not supported | 1.2 |
| ≥ 4 GB | 4b | 32768 | q8_0 | CUDA, Metal | 2.2 + 0.1 (MTP) |
| ≥ 8 GB | 9b | 98304 | q8_0 | CUDA, Metal | 4.6 + 0.3 (MTP) |
| ≥ 12 GB | 9b | 163840 | f16 | CUDA, Metal | 8.3 + 0.3 (MTP) |
| ≥ 16 GB | 27b | 98304 | q8_0 | CUDA, Metal | 11.5 + 0.2 (MTP) |
| ≥ 20 GB | 27b | 98304 | f16 | CUDA, Metal | 14.5 + 0.2 (MTP) |
| ≥ 24 GB | 27b | 163840 | f16 | CUDA, Metal | 18.8 + 0.2 (MTP) |

The **Effective memory** column is the memory actually used: the first number without MTP, then `+ X (MTP)` is the addition of the draft head when speculative decoding is enabled. MTP is only recommended on CUDA and Metal (see `llm/README.md`).

Corresponding commands, with `-C 13` (replace with the version suited to your driver):

```bash
bash llm/cuda/run.sh -C 13 -M 2b  -c 32768  -q q8
bash llm/cuda/run.sh -C 13 -M 4b  -c 32768  -q q8  -s
bash llm/cuda/run.sh -C 13 -M 9b  -c 98304  -q q8  -s
bash llm/cuda/run.sh -C 13 -M 9b  -c 163840 -q f16 -s
bash llm/cuda/run.sh -C 13 -M 27b -c 98304  -q q8  -s
bash llm/cuda/run.sh -C 13 -M 27b -c 98304  -q f16 -s
bash llm/cuda/run.sh -C 13 -M 27b -c 163840 -q f16 -s
```

The `< 8 GB` tier is not intended for agentic use. For a **simple chat** (without an agent), a context of `32768` is enough; for **agentic** use (OpenHands, long tasks), keep a large context (`98304` to `163840`). Fill in the **same** context size in the connecting tool (see `openwebui/README.md` for a simple chat, `openhands/README.md` for an agent).

## Common problems

| Symptom | Probable cause and solution |
| --- | --- |
| `ERROR: -C is required` | The CUDA version was not given. Relaunch with `-C 11`, `-C 12` or `-C 13` (see "CUDA versions"). |
| `ERROR: unsupported CUDA major version` | `-C` must be `11`, `12` or `13`. |
| `CUDA driver version is insufficient for CUDA runtime version` | The driver is too old for the chosen version. Take a lower version with `-C`, or update the driver. |
| `Docker is required` | Docker is not installed. |
| `the Docker daemon is not responding` | Docker is not started. Launch Docker Desktop and wait until it is ready. |
| `container bonsai-llm-cuda is already running` | A server is already running. Stop it with `docker stop bonsai-llm-cuda`. |
| `port 8123 is already in use` | Another process is already listening. Stop it, or change the port with `-p`. |
| `TIMEOUT after ~180s` | The server did not respond. Look at `build/logs/bonsai-llm.out`: most often a lack of VRAM (reduce `-M` or `-c`). |
| `-s needs a model with an MTP draft head` | The chosen preset does not embed a draft head (see `-l`, `MTP` column: only `2b` has none). Take `4b`, `9b` or `27b`, or remove `-s`. |
| CUDA error at compilation | The GPU architecture is not in the image. Add it to `cuda.<version>.arch` in `llm/config.yaml` (see "Rebuilding for other GPUs"). |

## Options

| Option | Description |
| --- | --- |
| `-C CUDA` | CUDA major version: `11`, `12` or `13` (**mandatory**). |
| `-u` | Rebuilds the image and updates the downloaded model. |
| `-p PORT` | HTTP server port (defined in `llm/config.yaml`). |
| `-g GPU_DEVICE` | NVIDIA GPU index (default: `0`). |
| `-M MODEL` | Chooses a model: a preset (see `-l`) or `repo:file.gguf`. |
| `-m PATH` | Uses a custom GGUF file from the host. |
| `-t THREADS` | Number of CPU threads. |
| `-c CONTEXT` | Context size (defined in `llm/config.yaml`). |
| `-q KV` | KV cache type: `q8` (default) or `f16`. |
| `-s` | Enables MTP speculative decoding (model with a draft head). |
| `-l` | Lists the available model presets. |
| `-h` | Displays the help. |

The `-m` and `-M` options are mutually exclusive.

## Further information

### Files created in `llm/cuda/build/`

| Path | Content |
| --- | --- |
| `build/models` | The `.gguf` model file. |
| `build/logs/bonsai-llm.out` | The server log. |

### Checking and stopping the server

```bash
curl http://127.0.0.1:8123/health
docker stop bonsai-llm-cuda      # to stop it
tail -f llm/cuda/build/logs/bonsai-llm.out
```

### Rebuilding for other GPUs

Each version compiles `llama.cpp` for the architectures listed in `cuda.<version>.arch` of `llm/config.yaml`: `61;70;75;80;86;89;90` for `11` (Pascal/Volta included), `75;80;86;89;90` for `12`, and `75;80;86;89;90;120` for `13` (the fork converts `120` to `120a`, required for Blackwell FP4 tensors). The image therefore covers most GPUs without rebuilding. To target another architecture, add it in `llm/config.yaml`, then relaunch with `-u`.

To build the image by hand, pass the same arguments as `run.sh`:

```bash
docker build \
  --build-arg DEBIAN_RELEASE=13 \
  --build-arg CUDA_MM=13-2 \
  --build-arg CMAKE_CUDA_ARCHITECTURES="75;89" \
  -t bonsai-cuda:13.2 llm/cuda
```

To launch the coding agent on top of it, see `openhands/run.sh`. For a simple chat interface, see `openwebui/run.sh`.
