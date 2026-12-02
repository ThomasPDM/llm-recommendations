# AGENTS.md

## Project overview

Repository that runs a local LLM and points coding agents at it. Four parts:

- `llm/` — the model server, one backend per machine type (`metal`, `cuda`, `cpu`).
- `openhands/` — the autonomous agent: a whole task is delegated to it, run alone.
- `opencode/` — the interactive agent for coding yourself (recommended).
- `openwebui/` — a chat front end in the browser: a pure UI pointed at any OpenAI-compatible API.

## LLM configuration

`llm/config.yaml` is the single source of truth for shared defaults and the
model catalog. `llm/lib.sh` is a dependency-free loader sourced by every backend
script; it exposes `config_get`, `model_list` and `model_resolve`. Backend
scripts must read defaults from the config rather than hard-coding them, and CLI
flags override the config.

Models come from the PrismML family on Hugging Face (`prism-ml/...`); see
`llm/README.md`. A preset whose file embeds a multi-token-prediction draft head
carries `mtp: true`, which is what `-s` requires; `model_resolve` exposes it as
`MODEL_MTP`. The `mtp` section holds the speculative-decoding knobs, per
backend. The KV cache type defaults to `q8_0` and is overridable with `-q q8|f16`.

The `cuda` section of the same file maps each CUDA major (`11`, `12`, `13`) to
its Debian base image, toolkit package suffix and architecture list.
`llm/cuda/run.sh` requires `-C 11|12|13` and builds `llm/cuda/Dockerfile` with
those values, one tagged image per version. Only the `13` image has been built
and tested; `11` and `12` are untested so far.

## Conventions

- Backend scripts are heavily commented documentation-style shell; keep that
  style when editing them.
- Shell files: run `bash -n` after editing.
- Documentation is bilingual: `README.md` is English and `fr-README.md` is the
  original French. Each version links the other at the top (`README.md` links
  `fr-README.md` and vice versa), and README cross-references stay within the
  same language. Keep both versions in sync when editing one.
- READMEs must not hard-wrap lines: keep each paragraph, list item and table row
  on a single line so a PDF export does not break mid-sentence.
- `llm/README.md` holds the shared picture (PrismML models, backend links, the
  model catalog and the memory-tier table, then Connection, Speculative decoding
  (MTP) and Shared configuration). Each backend README follows the same plan:
  Requirements, Getting started (mentioning the `build/` directory and disk
  space), Recommended configuration by memory (the same tier table), Common
  problems, Options, Further information. Keep the three backends in sync when
  editing one.
- The model is a reasoning model. Keep thinking enabled at maximum effort
  (`xhigh`) in the agent directories (`opencode/`, `openhands/`); the shipped
  `opencode/config/opencode.json` forces it through `body.chat_template_kwargs`.
