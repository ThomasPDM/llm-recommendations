[Version française](fr-README.md)

# LLM

This folder contains the language model server, with one backend per machine type. Each backend is a script that prepares everything (compilation, model) and then exposes an OpenAI-compatible API.

## The PrismML "Ternary Bonsai" models

The scripts are made for the models published by PrismML on [https://huggingface.co/prism-ml](https://huggingface.co/prism-ml). They are interesting for local inference because they are **heavily quantized**: the weights are *ternary* (`{-1, 0, +1}` with an FP16 scale per group), which is about **1.8 to 2.2 bits per weight** instead of 16. A 27B model thus fits in less than 8 GB, and a 9B in less than 3 GB.


## Connection

The server exposes an API compatible with OpenAI's, so any tool able to connect to it can use it on port `8123`:

| Parameter | Value |
| --- | --- |
| Base URL | `http://127.0.0.1:8123/v1` (from your machine) |
| Base URL | `http://host.docker.internal:8123/v1` (from a Docker container) |
| Model name | `coding-llm` (configurable alias) |
| API key | Any non-empty string |

The server exposes an API compatible with OpenAI's: any tool able to connect to it can therefore use it. Fill in the **same** context size as the backend, and any non-empty API key.



## Choosing your backend

Each backend has its own `README.md`, with its dependencies, the recommended configuration by memory, its common problems and its options.

| Folder | Backend | Use it on |
| --- | --- | --- |
| [`llm/metal`](metal/README.md) | Apple Silicon (Metal) | An Apple Silicon Mac. |
| [`llm/cuda`](cuda/README.md) | CUDA (Debian container, depending on the CUDA version) | A Linux machine with an NVIDIA GPU, or Windows via WSL2. |
| [`llm/cpu`](cpu/README.md) | CPU (Debian 13 container) | A machine without a GPU, or Windows via WSL2. |

Each backend recommends a model and a context according to the memory of your machine: see the "Recommended configuration by memory" section of its `README.md`.

## Choosing a model and a context

The model (`-M`), the context size (`-c`) and the attention cache type (`-q`) are chosen together. These models use **hybrid attention** (3 linear layers for 1 full layer): only a quarter of the layers use a K/V cache, so it stays small even at a large context.

The model catalog:

| Preset | Model | Disk space | Speed | Quality |
| --- | --- | ---: | --- | --- |
| `2b` | Ternary Bonsai 2 2B | 0.52 GB | very fast | passable |
| `4b` | Ternary Bonsai 2 4B | 1.27 GB | fast | correct |
| `9b` | Ternary Bonsai 2 9B | 2.68 GB | medium | rather good |
| `27b` | Ternary Bonsai 2.5 27B | 7.49 GB | the slowest | good |

The disk space corresponds to the MTP file (see the "Speculative decoding (MTP)" section), which the scripts always use: the model weights plus a small draft head.

### Recommended configuration by memory

Choose the row according to the **total memory** of your machine (unified memory on Mac, RAM on CPU). If you have a **dedicated GPU**, compare the **Effective memory** column to your VRAM instead.

| Total memory | Model | Context | KV cache | MTP (optional) | Effective memory (GB) |
| --- | --- | ---: | --- | --- | --- |
| < 4 GB | 2b | 32768 | q8_0 | not supported | 1.2 |
| ≥ 4 GB | 4b | 32768 | q8_0 | CUDA, Metal | 2.2 + 0.1 (MTP) |
| ≥ 8 GB | 9b | 98304 | q8_0 | CUDA, Metal | 4.6 + 0.3 (MTP) |
| ≥ 12 GB | 9b | 163840 | f16 | CUDA, Metal | 8.3 + 0.3 (MTP) |
| ≥ 16 GB | 27b | 98304 | q8_0 | CUDA, Metal | 11.5 + 0.2 (MTP) |
| ≥ 20 GB | 27b | 98304 | f16 | CUDA, Metal | 14.5 + 0.2 (MTP) |
| ≥ 24 GB | 27b | 163840 | f16 | CUDA, Metal | 18.8 + 0.2 (MTP) |

The **Effective memory** column is the memory actually used: the first number without MTP, then `+ X (MTP)` is the addition of the draft head when speculative decoding is enabled. `9b` at context `98304` with a `q8_0` cache is the default configuration. Speed and quality are indicative: only `27b` has figures published by PrismML.

The **KV cache** (`-q`) defaults to `q8_0` (virtually lossless, half the memory of `f16`) or `f16` (reference quality, twice the memory). `q4_0` is not offered: PrismML classifies it as experimental and it degrades quality.

### Agentic use: prefer a large context

For a coding agent (OpenHands, long tasks), a wide window is recommended: **from 98304 to 163840 tokens**. `27b` is preferable if memory allows. Example:

```bash
bash llm/metal/run.sh -M 27b -c 98304 -q q8 -s    # or -c 163840 -q f16
```

This choice comes from usage experience and remains **subjective**: `98304` as a comfortable minimum for agent use, and `163840` as sufficient; beyond that, the gain seems negligible. Fill in the **same** context size in the tool that connects to the server.

## Speculative decoding (MTP)

The `4b`, `9b` and `27b` models exist in an **MTP** variant: the file contains, in addition to the model, a small draft head that guesses the next tokens. The main model then verifies these tokens in a single pass and keeps only those it would have produced itself: the output is therefore equivalent, only the speed changes. The gain is about **1.5 to 1.8x** in generation on CUDA, and about **1.1x** on Metal.

Speculative decoding is **disabled by default**; enable it with `-s`. It is only available on a model that embeds the head (see `-l`, `MTP` column) and is **not recommended on CPU** (not measured): it is therefore recommended on CUDA and Metal, where it is available.

```bash
bash llm/cuda/run.sh -C 13 -M 9b -c 98304 -q q8 -s
```

Note: the head re-reads the prompt, so the *prefill* (prompt processing) is a bit slower with MTP (10 to 25% on CUDA). For long prompts followed by short answers, MTP can therefore slow the whole thing down; in that case, leave `-s` aside.

## Shared configuration

The values shared by the three backends live in `llm/config.yaml`: the default model, the model catalog, the port, the context, the KV cache type (`q8_0` or `f16`) and the MTP speculative decoding settings. Changing this file changes the behavior of all backends at once.

To try another model without editing the config:

```bash
bash llm/cuda/run.sh -l          # lists the presets (MTP column included)
bash llm/cuda/run.sh -C 13 -M 27b      # uses a preset
bash llm/cuda/run.sh -C 13 -M prism-ml/Ternary-Bonsai-2-4B-gguf:Ternary-Bonsai-2-4B-PQ2_0-MTP-Q8_0.gguf
```

To add a model permanently, add an entry under `models:` in `llm/config.yaml` with the Hugging Face repository, the `.gguf` file name and, if the file embeds a draft head, `mtp: true`.

### Automatic idle sleep

By default, the server goes to sleep after `sleep_idle_seconds` seconds without a request (600 s, i.e. 10 minutes). Sleep **unloads the model** and frees the memory, GPU included; the next request reloads it automatically, which adds a few seconds of delay.

Set `server.sleep_idle_seconds` in `llm/config.yaml`:

- `-1`: disables sleep (the model stays loaded permanently);
- `600`: default value;
- any other value: idle delay in seconds before sleeping.
