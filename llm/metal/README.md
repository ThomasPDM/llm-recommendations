[Version française](fr-README.md)

# LLM on Apple Silicon Mac (Metal)

This folder runs the model natively on macOS, with **Metal** GPU acceleration. It is the backend to use on an Apple Silicon Mac. For the overview of the models and the shared settings, see `llm/README.md`.

## Requirements

- An **Apple Silicon** Mac (M1 chip or newer).
- An up-to-date macOS and [Homebrew](https://brew.sh/) installed.
- An internet connection for the **first** launch. After that, everything works offline.

The script automatically installs the missing tools through Homebrew (`cmake`, `git`, `python3`) and creates a Python environment for the Hugging Face tool.

## Getting started

```bash
bash llm/metal/run.sh
```

The script prepares everything automatically, then starts the model server:

1. It checks that you are indeed on an Apple Silicon Mac.
2. It installs the necessary tools through Homebrew (cmake, git, python3).
3. It creates a Python environment and installs the Hugging Face command-line tool.
4. It clones PrismML's `llama.cpp` fork, then compiles it with Metal support.
5. It downloads the model in GGUF format.
6. It starts the `llama-server` on port 8123.

Everything is stored in the `llm/metal/build/` folder created next to this script. Since the files stay there, the next launch does not re-download or recompile anything: it no longer needs the internet.

**Disk space.** The `build/` folder takes about **2 GB** (the `llama.cpp` repository and compilation, the Python environment), plus the model file ("Disk space" column of `llm/README.md`: from ~0.5 GB for `2b` to ~7.5 GB for `27b`). So plan for **~2.5 to 9.5 GB** depending on the model.

## Recommended configuration by memory

The model (`-M`), the context (`-c`) and the KV cache (`-q`) are chosen according to the **unified memory** of your Mac. Choose the row according to the **total memory** of the machine.

| Total memory | Model | Context | KV cache | MTP (optional) | Effective memory (GB) |
| --- | --- | ---: | --- | --- | --- |
| < 4 GB | 2b | 32768 | q8_0 | not supported | 1.2 |
| ≥ 4 GB | 4b | 32768 | q8_0 | CUDA, Metal | 2.2 + 0.1 (MTP) |
| ≥ 8 GB | 9b | 98304 | q8_0 | CUDA, Metal | 4.6 + 0.3 (MTP) |
| ≥ 12 GB | 9b | 163840 | f16 | CUDA, Metal | 8.3 + 0.3 (MTP) |
| ≥ 16 GB | 27b | 98304 | q8_0 | CUDA, Metal | 11.5 + 0.2 (MTP) |
| ≥ 20 GB | 27b | 98304 | f16 | CUDA, Metal | 14.5 + 0.2 (MTP) |
| ≥ 24 GB | 27b | 163840 | f16 | CUDA, Metal | 18.8 + 0.2 (MTP) |

The **Effective memory** column is the memory actually used: the first number without MTP, then `+ X (MTP)` is the addition of the draft head when speculative decoding is enabled. MTP is recommended on Metal (see `llm/README.md`).

Corresponding commands:

```bash
bash llm/metal/run.sh -M 2b  -c 32768  -q q8
bash llm/metal/run.sh -M 4b  -c 32768  -q q8  -s
bash llm/metal/run.sh -M 9b  -c 98304  -q q8  -s
bash llm/metal/run.sh -M 9b  -c 163840 -q f16 -s
bash llm/metal/run.sh -M 27b -c 98304  -q q8  -s
bash llm/metal/run.sh -M 27b -c 98304  -q f16 -s
bash llm/metal/run.sh -M 27b -c 163840 -q f16 -s
```

The `< 8 GB` tier is not intended for agentic use. For a **simple chat** (without an agent), a context of `32768` is enough and frees memory; for **agentic** use (OpenHands, long tasks), keep a large context (`98304` to `163840`). Fill in the **same** context size in the connecting tool (see `openwebui/README.md` for a simple chat, `openhands/README.md` for an agent).

## Common problems

| Symptom | Probable cause and solution |
| --- | --- |
| `This script requires macOS` or `Apple Silicon required` | The machine is not an Apple Silicon Mac. Use `llm/cuda` or `llm/cpu`. |
| `Homebrew is required` | Install Homebrew from [https://brew.sh/](https://brew.sh/). |
| `Missing dependency: X ... run with -u` | Install the tool with `brew install X`, or relaunch with `-u`. |
| `Port 8123 is already occupied` | Another process is already listening. Stop it, or change the port with `-p`. |
| `llama-server was not built` | The compilation failed. Check the Xcode tools (`xcode-select --install`), then relaunch with `-u`. |
| `Custom model does not exist` | The path passed to `-m` is wrong. |
| The model download fails | Network or Hugging Face problem. Check the connection, then relaunch with `-u`. |
| Too slow, or memory error | Reduce the model (`-M 4b`) or the context (`-c 32768`). |
| `-s needs a model with an MTP draft head` | The chosen preset does not embed a draft head (see `-l`, `MTP` column: only `2b` has none). Take `4b`, `9b` or `27b`, or remove `-s`. |

## Options

| Option | Description |
| --- | --- |
| `-u` | Forces the update of the repository, the model and the Python environment. |
| `-p PORT` | HTTP server port (defined in `llm/config.yaml`). |
| `-M MODEL` | Chooses a model: a preset (see `-l`) or `repo:file.gguf`. |
| `-m PATH` | Uses a custom GGUF file instead of the default model. |
| `-t THREADS` | Number of CPU threads. |
| `-c CONTEXT` | Context size (defined in `llm/config.yaml`). |
| `-q KV` | KV cache type: `q8` (default) or `f16`. |
| `-s` | Enables MTP speculative decoding (model with a draft head). |
| `-l` | Lists the available model presets. |
| `-h` | Displays the help. |

The `-m` and `-M` options are mutually exclusive.

## Further information

### Files created in `llm/metal/build/`

| Path | Content |
| --- | --- |
| `build/llama.cpp` | The cloned and compiled `llama.cpp` repository. |
| `build/models` | The `.gguf` model file. |
| `build/cache` | The Hugging Face cache. |
| `build/hf-venv` | The Python environment and the Hugging Face tool. |
| `build/logs/bonsai-llm.out` | The server log. |

### Checking and stopping the server

```bash
curl http://127.0.0.1:8123/health      # {"status":"ok"} once the server is ready
tail -f llm/metal/build/logs/bonsai-llm.out
```

The server runs in the foreground: `Ctrl+C` in its terminal stops it.

To launch the coding agent on top of it, see `openhands/run.sh`. For a simple chat interface, see `openwebui/run.sh`.
