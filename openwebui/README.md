[Version française](fr-README.md)

# Open WebUI

This folder launches [Open WebUI](https://github.com/open-webui/open-webui), a **self-hosted chat interface** in your browser: a simple front end (UI) that plugs into any **OpenAI-compatible API** — the local server of `llm/`, but also OpenRouter, Ollama, LiteLLM, etc. It runs in a Docker container.

Unlike `opencode/` (coding yourself, assisted as you give instructions) and `openhands/` (handing a whole task to an autonomous agent), Open WebUI does **no** coding and no file access: it is a chat interface, general and lightweight.

The script uses the `:slim` image (about 197 MB, about 300 MiB at rest) and needs **nothing more** for a simple conversation: no external database, no extra service.

The script works on **macOS** and under **Linux** (including **WSL2**). It changes nothing outside Docker: no `sudo`, no `chmod`, nothing is written to your home folder.

## Prerequisites

- Docker installed and started.
- An OpenAI-compatible API within reach: the local server on port 8123 (see `llm/metal`, `llm/cuda` or `llm/cpu`), or a remote API (OpenRouter, Ollama, LiteLLM…).

## Getting started


```bash
bash openwebui/run.sh
```

Then open your browser at [http://127.0.0.1:8872](http://127.0.0.1:8872).

## First launch: creating an account

On the first start, Open WebUI knows no user: the **first account created becomes administrator**. It is an account **local** to the container, with no link to an online service, and there is no imposed password. This step only has to be done once: the accounts are kept in the Docker volume (see "Your data (Docker volume)").

Since listening is limited to `127.0.0.1` by default, the interface is reachable only from your machine.

## Pointing to an OpenAI-compatible API

The script already plugs the interface into the local server (`http://host.docker.internal:8123/v1`). To use another API, override the base URL and the key at launch:

| API | Base URL (`OPENAI_API_BASE_URL`) | Key (`OPENAI_API_KEY`) |
| --- | --- | --- |
| Local server (`llm/`) | `http://host.docker.internal:8123/v1` (default) | any string, for example `local` |
| OpenRouter | `https://openrouter.ai/api/v1` | your OpenRouter key |
| Ollama | `http://host.docker.internal:11434/v1` | any string, for example `ollama` |
| LiteLLM | `http://host.docker.internal:4000/v1` | the key configured in LiteLLM |

Example with OpenRouter:

```bash
OPENAI_API_BASE_URL=https://openrouter.ai/api/v1 \
OPENAI_API_KEY=sk-or-... \
SKIP_LLM_CHECK=1 \
bash openwebui/run.sh
```

The `SKIP_LLM_CHECK=1` skips the connection check to the local server, useless for a remote API.

These variables apply only **on the first start**: once the instance is initialized, Open WebUI keeps its settings in its volume and ignores the variables. To change API without losing the history, change it in the interface settings; to start again from the variables, delete the volume (see "Your data (Docker volume)").

## What the `:slim` image does not do

The `:slim` image deliberately does **not** embed an embedding model. Direct consequence:

- **Simple conversation** works without anything more.
- **Web search**, **RAG** (documents, knowledge base) and **document analysis** do not work as is: they require an embedding engine, local or through an API.

This is exactly the scope intended here: a lightweight chat interface. If you want these features, add an embedding engine in the interface, which goes beyond this folder.

## Context size

A conversation does not need as wide a window as an agent: **`32768` is enough** in most cases and speeds up the answers. So launch the server with `-c 32768` (or the backend default) for pure chat. Nothing to set on the Open WebUI side: the model announces its own window.

## Your data (Docker volume)

The instance keeps **everything** in a Docker named volume `open-webui`, mounted on `/app/backend/data`:

- the SQLite database `webui.db`: accounts and conversation histories;
- the instance settings (which is also what explains the behavior described above);
- the uploaded files.

The script starts the container with `--rm`: **stopping the container erases nothing**. The volume survives as long as you do not delete it yourself.

| Need | Command |
| --- | --- |
| See where the volume lives | `docker volume inspect open-webui` (`Mountpoint` field) |
| List the contents | `docker run --rm -v open-webui:/data alpine ls -la /data` |
| Back up | `docker run --rm -v open-webui:/data -v "$PWD":/backup alpine tar -C /data -czf /backup/openwebui-backup.tgz .` |
| Restore | `docker run --rm -v open-webui:/data -v "$PWD":/backup alpine tar -C /data -xzf /backup/openwebui-backup.tgz` |
| Delete (start from scratch) | `docker stop openwebui-$(whoami)`, then `docker volume rm open-webui` |

On macOS, the `Mountpoint` field of `docker volume inspect` points inside the Docker virtual machine and is not directly explorable: use the `alpine` commands above to read, back up or restore the files.

If you chose another volume name with `OPENWEBUI_DATA`, replace `open-webui` with that name in all the commands.

Deleting the volume therefore erases the accounts and the whole history: the next start begins from a fresh instance, with a new first administrator account.

## Common problems

**The port is already in use**
The script stops if port 8872 is already in use. Choose another port with `OPENWEBUI_PORT`.

**"the Docker daemon is not responding"**
Docker is not started. Launch Docker Desktop, wait until it is ready, then relaunch the script.

**The container cannot reach the API**
Check that the local server is still running, and that the base URL does use `host.docker.internal` (and not `127.0.0.1`). For a remote API, pass `SKIP_LLM_CHECK=1`.

**My environment variables change nothing**
Once the instance is initialized, Open WebUI reads its settings in its volume and ignores the variables. Change the API in the interface settings to keep the history, or delete the volume to start again from the variables (see "Your data (Docker volume)").

## What the script does

1. It checks that the Docker daemon responds.
2. It checks that the container can reach the OpenAI-compatible API.
3. It starts the Open WebUI container, mounting the `open-webui` volume for the data.

## Environment variables

You can change the behavior of the script by defining these variables before launching the command (for example `OPENWEBUI_PORT=9000 bash openwebui/run.sh`).

| Variable | Default value | Description |
| --- | --- | --- |
| `OPENWEBUI_IMAGE` | `ghcr.io/open-webui/open-webui:slim` | Open WebUI Docker image. |
| `OPENWEBUI_PORT` | `8872` | Port on which the interface is exposed. |
| `OPENWEBUI_BIND` | `127.0.0.1` | Listen address (localhost by default). |
| `OPENWEBUI_DATA` | `open-webui` | Docker volume name (or path) for the data. |
| `OPENAI_API_BASE_URL` | `http://host.docker.internal:8123/v1` | Base URL of the OpenAI-compatible API. |
| `OPENAI_API_KEY` | `local` | API key sent to this API. |
| `LLM_PORT` | `8123` | Port of the model server, used to build the default URL. |
| `SKIP_LLM_CHECK` | `0` | Set `1` to skip the connection check to the API (remote API). |

## About `host.docker.internal`

From a Docker container, the address `127.0.0.1` designates the container itself, not your machine. To reach a service running on your machine (the model server, Ollama, LiteLLM…), the special name `host.docker.internal` is used. Under Docker Desktop (macOS and Windows), this name is automatically linked to your machine's `localhost`. Under Linux, the script adds the mapping via `--add-host`.
