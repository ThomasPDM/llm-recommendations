# AGENTS.md

# General Rules (all languages)

## Environment & Execution
- OS: **Ubuntu**.
- Run commands from the repository root unless context dictates otherwise.
- Always use the project’s own tooling (e.g., `.venv/bin/python`, local `node_modules/.bin` binaries). Never rely on globally installed tools unless unavoidable.
- **Always** use relative path.
- **Do NOT use** `cd` command.
- Exception to the relative-path rule: the global rule files under `~/.config/opencode/` are referenced by absolute path and are only ever read, never executed against the repository.

## Code Style
- Write **clear, readable** code. Prefer self‑documenting names.
- **Do NOT comment your code** – no inline comments, no block comments, no docstrings.
- **No emoticons, smileys, or emojis** anywhere (code, comments, commit messages, explanations).

## Writing Style
- When you are writing markdown files, do not use the same line length restriction as for coding. Forcing line returns would mess any PDF file converted from markdown file.

## Error Handling
- **Do not include `try/except` (Python) or any error‑catching constructs** in code, regardless of language. Let errors surface naturally.

## Packaging
- **Do not automatically turn the code into an installable package** (no `pyproject.toml`, `setup.py`, `package.json`, `Cargo.toml`, etc.) unless explicitly requested.
- If the project already has packaging files, respect them but do not expand them beyond the user’s request.

## Testing – General Philosophy
- Practise **test‑driven development** (write tests first, then implementation).
- Tests must be **fast**. Avoid unnecessary I/O; mock external dependencies when feasible.
- Aim for **comprehensive coverage** (edge cases, error paths, typical usage) without sacrificing execution speed.
- The exact framework and file organisation are language‑specific (see below). If no language section exists, default to the most common testing framework for that language.

## Tool Usage (CLI Exploration)
- Do **not** create temporary files or scripts solely for testing or exploration. Inspect directly in the Terminal.
- Use only CLI tools for exploration: `pwd`, `ls`, `tree`, `wc -l`, `head`, `grep`, etc.

## Version Control (Git)
- If there is a git repository, after **each** file modification, make an **immediate, single‑file commit**:
  - Stage exactly the changed file: `git add <path-to-file>`
  - Commit with a concise, imperative message: `git commit -m "Update foo.py: add strict typing to parse_config()"`
  - Do **not** batch multiple files into one commit; commit each file change separately.
  - For renames or deletions, use `git mv` / `git rm` and commit with an intent message.
- Verify commits when helpful (`git status`, `git log -1 --stat`).
- If `git config user.name` / `user.email` are not set, **ask for real values** and set them locally via CLI before committing.
- Before doing commits, run the test pipeline.

## Project overview
- **Always** start by loading local `AGENTS.md` file in project directory if it exists.
- **After** your task is done, and you summarized the changes, **update** local `AGENTS.md` file in project directory if necessary. Also commit local `AGENTS.md` update.

# Conflict Resolution
If a user request conflicts with any rule in this document, **ask for clarification** and default to the rules above.

## Language-Specific Rules
- Language rules live in separate files under `~/.config/opencode/rules/`. Load only the ones that apply to the current repository, never all of them.
- Determine the language(s) of the repository **once per session, before the first change to code or tests**, from file extensions: `*.py` → Python, `*.js`/`*.jsx`/`*.ts`/`*.tsx`/`*.mjs`/`*.cjs` → JavaScript/TypeScript, `*.rs` → Rust, `*.c`/`*.h`/`*.cc`/`*.cpp`/`*.cxx`/`*.hh`/`*.hpp` → C/C++.
- **No language signal**: the repository contains no recognizable source code (documentation, data, notes, empty repository). Python is the default in this case.
- To load language-specific rules read `~/.config/opencode/rules/<language>.md` if such a file exists, for example with Python it would be `~/.config/opencode/rules/python.md`.
- Load a language file at most once per session, and never preemptively load a file for a language that is absent from the repository.