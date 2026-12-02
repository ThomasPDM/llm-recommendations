[Version française](fr-README.md)

# LLM on CPU (Debian container)

This folder runs the model on the **CPU only**, in a Debian 13 container. It is the backend to use when no GPU is available (Linux machine without an NVIDIA GPU, Windows via **WSL2** + Docker Desktop, etc.). For the overview of the models and the shared settings, see `llm/README.md`.

## Requirements

- Docker running.
- An internet connection for the **first** launch.

The `bonsai-cpu:13` image contains Debian 13 and a `llama.cpp` compiled for the CPU (with OpenBLAS); no GPU is required. The **model is not** in the image: it is downloaded once into `llm/cpu/build/models/`, then reused offline.

## Getting started

```bash
bash llm/cpu/run.sh
```

1. It builds the image if it is missing.
2. It downloads the model into `build/models/` (through the image, so no Python needed on the host).
3. It checks that the port is free.
4. It starts `llama-server` in a detached container and waits for `/health` to respond.

Everything is stored in the `llm/cpu/build/` folder created next to this script; subsequent launches are therefore **offline**.

**Disk space.** The Docker image weighs about **3 GB**, plus the model in `build/models/`: plan for **~3.5 to 10.5 GB** depending on the model.

## Recommended configuration by memory

The model (`-M`), the context (`-c`) and the KV cache (`-q`) are chosen according to the **RAM**. On CPU, a large model is markedly slower: prefer `2b` or `4b`, and only take `9b` or `27b` if you accept the slowness. Choose the row according to the **total memory** of the machine.

| Total memory | Model | Context | KV cache | MTP (optional) | Effective memory (GB) |
| --- | --- | ---: | --- | --- | --- |
| < 4 GB | 2b | 32768 | q8_0 | not supported | 1.2 |
| ≥ 4 GB | 4b | 32768 | q8_0 | CUDA, Metal | 2.2 + 0.1 (MTP) |
| ≥ 8 GB | 9b | 98304 | q8_0 | CUDA, Metal | 4.6 + 0.3 (MTP) |
| ≥ 12 GB | 9b | 163840 | f16 | CUDA, Metal | 8.3 + 0.3 (MTP) |
| ≥ 16 GB | 27b | 98304 | q8_0 | CUDA, Metal | 11.5 + 0.2 (MTP) |
| ≥ 20 GB | 27b | 98304 | f16 | CUDA, Metal | 14.5 + 0.2 (MTP) |
| ≥ 24 GB | 27b | 163840 | f16 | CUDA, Metal | 18.8 + 0.2 (MTP) |

The **Effective memory** column is the memory actually used: the first number without MTP, then `+ X (MTP)` is the addition of the draft head when speculative decoding is enabled. The **MTP** column only indicates the devices where it is recommended; on CPU it is not (not measured), so the commands below do not enable it.

Corresponding commands:

```bash
bash llm/cpu/run.sh -M 2b  -c 32768  -q q8
bash llm/cpu/run.sh -M 4b  -c 32768  -q q8
bash llm/cpu/run.sh -M 9b  -c 98304  -q q8
bash llm/cpu/run.sh -M 9b  -c 163840 -q f16
bash llm/cpu/run.sh -M 27b -c 98304  -q q8
bash llm/cpu/run.sh -M 27b -c 98304  -q f16
bash llm/cpu/run.sh -M 27b -c 163840 -q f16
```

The `< 8 GB` tier is not intended for agentic use. On CPU, do **not** necessarily take the largest model that fits in memory: inference becomes markedly slower as the model grows. For a **simple chat**, `32768` is enough, markedly speeds up the answers, and the `4b` model already offers a good speed/quality balance. This is only a starting point: try the different models and keep the one that suits you best, balancing inference speed and quality. The context has a significant compute cost on CPU, so fill in the **same** context size in the connecting tool (see `openwebui/README.md` for a simple chat, `openhands/README.md` for an agent).

## Common problems

| Symptom | Probable cause and solution |
| --- | --- |
| `Docker is required` | Docker is not installed. |
| `the Docker daemon is not responding` | Docker is not started. Launch Docker Desktop and wait until it is ready. |
| `container bonsai-llm-cpu is already running` | A server is already running. Stop it with `docker stop bonsai-llm-cpu`. |
| `port 8123 is already in use` | Another process is already listening. Stop it, or change the port with `-p`. |
| `TIMEOUT after ~180s` | The server did not respond. Look at `build/logs/bonsai-llm.out`: loading the model can take long on CPU. |
| Very slow answers | Reduce the context (`-c 32768`) or the model (`-M 4b`), and adjust the threads with `-t`. |
| `-s needs a model with an MTP draft head` | The chosen preset does not embed a draft head (see `-l`, `MTP` column: only `2b` has none). Take `4b`, `9b` or `27b`, or remove `-s`. |

## Options

| Option | Description |
| --- | --- |
| `-u` | Rebuilds the image and updates the downloaded model. |
| `-p PORT` | HTTP server port (defined in `llm/config.yaml`). |
| `-M MODEL` | Chooses a model: a preset (see `-l`) or `repo:file.gguf`. |
| `-m PATH` | Uses a custom GGUF file from the host. |
| `-t THREADS` | Number of CPU threads (default: left to `llama.cpp`). |
| `-c CONTEXT` | Context size (defined in `llm/config.yaml`). |
| `-q KV` | KV cache type: `q8` (default) or `f16`. |
| `-s` | Enables MTP speculative decoding (model with a draft head). |
| `-l` | Lists the available model presets. |
| `-h` | Displays the help. |

The `-m` and `-M` options are mutually exclusive.

## Further information

### Files created in `llm/cpu/build/`

| Path | Content |
| --- | --- |
| `build/models` | The `.gguf` model file. |
| `build/logs/bonsai-llm.out` | The server log. |

### Checking and stopping the server

```bash
curl http://127.0.0.1:8123/health
docker stop bonsai-llm-cpu      # to stop it
tail -f llm/cpu/build/logs/bonsai-llm.out
```

To launch the coding agent on top of it, see `openhands/run.sh`. For a simple chat interface, see `openwebui/run.sh`.
