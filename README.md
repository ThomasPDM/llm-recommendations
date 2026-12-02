[Version française](fr-README.md)

# Local LLM

This repository explains how to use a large language model (LLM) **locally**, without depending on an online service, and then how to plug tools into it, in particular coding agents and a chat interface. The server exposes an API compatible with OpenAI's, so any compatible tool can connect to it.

## Why a local LLM?

- **Privacy**: your prompts and your code never leave your machine.
- **No API cost**: no billed requests, no quota to watch.
- **Self-contained**: works offline, with no account and no remote API key.
- **Control**: you choose the model, the context size and the hardware.

## Repository contents

| Folder | Role | Details |
| --- | --- | --- |
| `llm/` | The model server, one backend per machine type (`metal`, `cuda`, `cpu`). | [`llm/README.md`](llm/README.md) |
| `openhands/` | Hand a **whole task** to an autonomous agent that runs it alone. | [`openhands/README.md`](openhands/README.md) |
| `opencode/` | **Code yourself**, assisted by the agent, in your terminal (recommended). | [`opencode/README.md`](opencode/README.md) |
| `openwebui/` | **Chat** in your browser, through a self-hosted chat interface plugged into any OpenAI-compatible API. | [`openwebui/README.md`](openwebui/README.md) |
