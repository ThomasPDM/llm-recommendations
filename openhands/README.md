[Version française](fr-README.md)

# OpenHands Agent Canvas

This folder launches [OpenHands](https://github.com/All-Hands-AI/OpenHands), an **autonomous** agent: you hand it a **whole task** and it runs it alone, all the way through, without you having to steer it. It runs in a Docker container and plugs into the local model server exposed by one of the `llm/` backends.

To code yourself, assisted as you give instructions, prefer `opencode/`.

The script works on **macOS** and under **Linux** (including **WSL2**). It changes nothing outside your home folder: no `sudo`, no `chmod`, nothing is written anywhere other than `$HOME`.

## Prerequisites

- Docker installed and started.
- An LLM backend running on port 8123 (see `llm/metal`, `llm/cuda` or `llm/cpu`).

## Getting started


```bash
bash openhands/run.sh
```

Then open your browser at [http://127.0.0.1:8871/canvas](http://127.0.0.1:8871/canvas).

## First launch: the "add a backend" window

On the first opening of [http://127.0.0.1:8871/canvas](http://127.0.0.1:8871/canvas), OpenHands shows an **"add a backend"** window. It is not for declaring a model provider, but for registering the local OpenHands instance launched by `openhands/run.sh`. You must fill it in before you can use the agent.

| Field | Value to enter |
| --- | --- |
| Host name | a free name of your choice, for example `local` |
| API key | `some-long-random-secret-that-is-the-api-key` |

The API key must be **exactly** the value exported by the script (`LOCAL_BACKEND_API_KEY`). If you change it in `openhands/run.sh`, enter the same value here.

This step only has to be done once.

## Configuring OpenHands

After opening [http://127.0.0.1:8871/canvas](http://127.0.0.1:8871/canvas), configure the model in the OpenHands settings. These steps only have to be done once.

LLM settings:

1. Model: `openai/coding-llm`.
2. Base URL: `http://host.docker.internal:8123/v1`.
3. API key: any non-empty string, for example `local`.
4. Context size: `98304` (backend default, or the value passed with `-c`).
5. Reasoning mode (thinking): **leave it enabled, at its maximum budget**. The model reasons by default at maximum effort (`xhigh`); do not disable it and do not reduce the budget, that is what gives the best answers. Reasoning consumes tokens and time: expect slower but more reliable answers.
6. "Reasoning Summary": `Concise`.
7. Streaming: enabled.
8. If the LLM is slow enough, perhaps increase the "timeout"; by default the wait time for an LLM answer is 300s, and if the inferred tokens per second is too low, the task will stop with an error.

Agent settings:

1. Enable "Memory Condensation".
2. Set "Max Size" to **75 %** of the context window, i.e. `73728` for a context of `98304` (or `122880` for `163840`).

## Retrieving the files produced by the agent

The agent writes into a folder **shared** between the container and your machine:

| Side | Path |
| --- | --- |
| Your machine | `~/projects` (changeable with `OPENHANDS_PROJECTS`) |
| Container | `/projects` |

Each conversation has its **own subfolder, named by the conversation identifier**. This identifier appears in the OpenHands interface (conversation list and address bar). The files produced by the agent therefore end up directly on your machine:

```text
~/projects/<conversation-identifier>/
```

Nothing is locked inside the container: simply open this folder on your machine to retrieve the files.

## Context size

For **agentic** use (long tasks, changes across several files), a wide context window is recommended: **from 98304 to 163840 tokens**, the backend default being `98304`. Launch the backend with the chosen value, for example:

```bash
bash llm/cuda/run.sh -C 13 -c 163840    # or -c 98304
```

Then enter the **same** value at point 4 above, and "Max Size" at 75 % of that value (`122880` for `163840`, `73728` for `98304`). This choice comes from our own usage experience and remains **subjective**: `98304` is a comfortable minimum for an agent, `163840` is enough, and beyond that the gain is not guaranteed. A larger context costs little memory here, thanks to the quantized attention cache; the detail is in `llm/README.md`.

## Common problems

**The port is already in use**
The script stops if port 8871 is already in use. Choose another port with `OPENHANDS_PORT`.

**"the Docker daemon is not responding"**
Docker is not started. Launch Docker Desktop, wait until it is ready, then relaunch the script.

**The container cannot reach the model**
Check that the LLM backend is still running, and that the base URL does use `host.docker.internal` (and not `127.0.0.1`) in the OpenHands settings.

**File sharing problem on macOS**
Docker Desktop only shares the folders under `/Users` and `/Volumes` by default. Keep `~/openhands-home` and `~/projects` in these locations, or add your folder in Docker Desktop > Settings > Resources > File sharing.

## What the script does

1. It checks that the Docker daemon responds.
2. It prepares two folders on your machine: `~/openhands-home` (the home folder seen by the container) and `~/projects` (your code projects).
3. It checks that the container can indeed write into these folders.
4. It checks that the container can reach the model server.
5. It starts the OpenHands container.

## Environment variables

You can change the behavior of the script by defining these variables before launching the command (for example `OPENHANDS_PORT=9000 bash openhands/run.sh`).

| Variable | Default value | Description |
| --- | --- | --- |
| `OPENHANDS_IMAGE` | `ghcr.io/openhands/agent-canvas:latest` | OpenHands Docker image. |
| `OPENHANDS_PORT` | `8871` | Port on which OpenHands is exposed. |
| `OPENHANDS_BIND` | `127.0.0.1` | Listen address (localhost by default). |
| `OPENHANDS_PROJECTS` | `$HOME/projects` | Folder of your projects, mounted in the container. |
| `OPENHANDS_HOME` | `$HOME/openhands-home` | Home folder of the container. |
| `LLM_PORT` | `8123` | Port of the model server on your machine. |
| `SKIP_LLM_CHECK` | `0` | Set `1` to skip the connection check to the model (if you use a remote model). |

## About `host.docker.internal`

From a Docker container, the address `127.0.0.1` designates the container itself, not your machine. To reach a service running on your machine, the special name `host.docker.internal` is used. Under Docker Desktop (macOS and Windows), this name is automatically linked to your machine's `localhost`. Under Linux, the script adds the mapping via `--add-host`.
