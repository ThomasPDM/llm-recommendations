[Version française](fr-README.md)

# OpenCode

This folder documents the use of [OpenCode](https://opencode.ai), an **interactive** coding agent: you code yourself and the agent assists you as you give instructions. It plugs into the local model server exposed by one of the `llm/` backends.

Conversely, `openhands/` is for handing a **whole task** to an autonomous agent that runs it alone, without you having to steer it.

We recommend the **terminal version** (TUI): it stays in your shell, as close as possible to your code, with no browser or container to manage. Installation and documentation: [https://opencode.ai/docs/](https://opencode.ai/docs/).

## Connecting to the local server

The [`config/`](config/) folder contains a ready-to-use OpenCode configuration: it plugs OpenCode into the local server, exposes the `coding-llm` model and makes it the **only** model used. Copy it into your global configuration:

```bash
cp -r opencode/config/. ~/.config/opencode/
```

## Recommended configuration

| File | Role |
| --- | --- |
| `config/opencode.json` | Plugs OpenCode into the local server (`coding-llm`) and makes it the only available provider. Also sets the permission rules. |
| `config/AGENTS.md` | General instructions given to the agent: git, tests, style, execution. |
| `config/rules/<language>.md` | Language-specific rules (`python`, `javascript`, `rust`, `cpp`), loaded only when the repository contains that language. |

A few points for customization:

- The server must run on port `8123` (see [`llm/README.md`](../llm/README.md)). If you change the port, the alias (`coding-llm`) or the context (`98304`), update `settings.baseURL` and `models.coding-llm.limit.context` in `config/opencode.json` accordingly (reference values in `llm/config.yaml`).
- The two `policies` entries remove all other providers. Delete them to be able to choose a remote model in `/models` again.
- To add another language, create `config/rules/<language>.md` and reference it from `config/AGENTS.md`, as for `rules/python.md`.

The configuration reloads after each save, without restarting OpenCode.

## Reasoning mode (thinking)

The local model is a **reasoning** model: it thinks before answering. Our recommendation is to **always leave it in reasoning mode, at its maximum budget** — that is what gives the best answers, especially on code and multi-step tasks.

The provided configuration already forces this behavior for the `coding-llm` model (`body.chat_template_kwargs` field of `config/opencode.json`):

- `enable_thinking: true`: reasoning stays enabled;
- `reasoning_effort: "xhigh"`: maximum effort (the model also accepts `medium`, shorter).

Reasoning consumes tokens and time: expect slower but more reliable answers. Reasoning is returned in the `reasoning_content` field, which OpenCode displays separately from the answer. For a simple question where you prefer speed, you can remove this `body` field from the model.
