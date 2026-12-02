# Python‑Specific Rules

Scope: applies when `~/.config/opencode/AGENTS.md` routes to this file, that is, when the repository contains Python code, or when the repository contains no recognizable code of another language (Python is the default).
These rules are mandatory and have the same authority as `~/.config/opencode/AGENTS.md`. If a user request conflicts with them, ask for clarification and default to these rules.

## Virtual Environment & Dependencies
- **Always** use the repository’s virtual environment: `.venv/bin/python` (relative to repo root).
- For `pip`, use `.venv/bin/pip`. Never touch the system `python` or `pip`.
- **Keep `requirements.txt` up‑to‑date**: after installing any new package, only write package names not versions.
- **Keep `specified_requirements.txt` up‑to‑date**: after installing any new package, run  
  `.venv/bin/pip freeze > specified_requirements.txt`. Also write the Python version as a commentary on top of dependencies in `specified_requirements.txt`.
- If the project uses a different dependency manager (`pip-tools`, `poetry`), follow that convention.

## Typing (Strictest Possible)
- **Typing is mandatory** everywhere.
- Make all function signatures explicit and fully typed.
- Avoid the `typing` module, prefer default Python typing (`dict[str,str]` instead of `Dict[str,str]`, `int | float` instead of `Union[int,float]`, etc.).

## File & Path Handling
- Always use `os.path` (not `pathlib`).
- Construct paths **relative to the current file’s directory**:  
  `os.path.join(os.path.dirname(__file__), 'subdir', 'file.ext')`

## Environment Variables
- Never hard‑code secrets. Read them from `os.environ`.
- If the project already uses `python-dotenv`, you may load a `.env` file; otherwise simply document which variables are expected.

## Testing – Python Specifics
- **Framework**: `unittest` (do **not** introduce `pytest` unless the project already uses it).
- **Directory**: all tests live in a `tests/` folder at the repository root.
- **Organisation**: create multiple test files, each containing multiple test classes that logically group related tests.
- **Coverage & speed**: design tests to cover most potential issues while keeping the suite fast. Mock external services and avoid heavy fixtures.
- **Execution command**:  
  `.venv/bin/python -m unittest discover -s tests -v`, use that exact command.
- Tests pass only when every class in `tests/` succeeds (zero failures, zero errors).

## Package Creation
- **Do not** create a `pyproject.toml`, `setup.cfg`, or `setup.py` unless explicitly requested by the user.