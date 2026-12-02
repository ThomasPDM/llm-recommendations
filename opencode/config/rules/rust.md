# Rust‑Specific Rules

Scope: applies when `~/.config/opencode/AGENTS.md` routes to this file, that is, when the repository contains Rust code (`*.rs`).
These rules are mandatory and have the same authority as `~/.config/opencode/AGENTS.md`. If a user request conflicts with them, ask for clarification and default to these rules.

## Toolchain & Dependencies
- **Always** use `cargo` and the project’s pinned toolchain (`rust-toolchain.toml`). Never rely on globally installed binaries.
- Use the project’s own commands: `cargo build`, `cargo test`, `cargo clippy`, `cargo fmt`.
- **Keep `Cargo.lock` in sync** with `Cargo.toml` and never edit it by hand.
- Do **not** add a dependency without need. Prefer the standard library and existing crates.

## Types & Safety
- Leverage the type system: encode invariants in types rather than in runtime checks.
- Avoid `unsafe`. When it is unavoidable, isolate it in a small module and state its safety contract explicitly.
- No `unwrap()`, `expect()` or panics in library code; return `Result` or `Option` and let the caller decide. Tests may unwrap.
- Avoid a `.clone()` used only to satisfy the borrow checker; prefer borrowing.

## Error Handling
- Return `Result` with the project’s error type (`thiserror`, `anyhow` or the crate’s own enum) and follow the existing convention.
- Do not swallow errors; propagate them with `?`.

## Formatting & Linting
- Run `cargo fmt` on every change.
- `cargo clippy --all-targets -- -D warnings` must pass; fix lints rather than allowing them.

## Modules & Visibility
- Keep the public surface minimal: prefer private items and `pub(crate)` over `pub`.
- Re-export only what the crate’s API intends to expose.

## Environment Variables
- Read them from `std::env`. Never hard‑code secrets, and document which variables are expected.

## Testing – Rust Specifics
- **Unit tests** live in a `#[cfg(test)]` module in the same file as the code they cover.
- **Integration tests** live under `tests/` and use the crate as an external consumer.
- **Coverage & speed**: cover most potential issues while keeping the suite fast. Avoid heavy fixtures and real I/O.
- **Execution command**: `cargo test`, use that exact command.
- Tests pass only when the whole suite succeeds (zero failures, zero errors).

## Crate Creation
- **Do not** create a new crate, workspace member or scaffold unless explicitly requested by the user.
