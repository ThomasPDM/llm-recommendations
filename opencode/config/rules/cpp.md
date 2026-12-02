# C / C++‑Specific Rules

Scope: applies when `~/.config/opencode/AGENTS.md` routes to this file, that is, when the repository contains C or C++ code (`*.c`, `*.h`, `*.cc`, `*.cpp`, `*.cxx`, `*.hh`, `*.hpp`).
These rules are mandatory and have the same authority as `~/.config/opencode/AGENTS.md`. If a user request conflicts with them, ask for clarification and default to these rules.

## Toolchain & Dependencies
- **Always** use the project’s build system (CMake, Meson, Make) and its configured compiler. Never install toolchains globally.
- Match the standard the project already targets (`C17`, `C++20`, …); do not raise or lower it without need.
- Do **not** add a dependency without need. Prefer the standard library and existing dependencies.

## Memory & Safety
- Prefer RAII and the standard containers (`std::vector`, `std::string`, `std::unique_ptr`); avoid raw `new` and `delete`.
- In C, pair every allocation with a free on every path and never leak. In C++, follow the Rule of Zero and implement the Rule of Five only when ownership demands it.
- Do not rely on undefined behavior. Avoid unsafe casts (`reinterpret_cast`, C‑style casts) and unchecked pointer arithmetic.
- Use fixed‑width types (`int32_t`, `uint64_t`) for binary, serialized and hardware data.

## Types & Qualifiers
- Mark everything that does not change `const`; use `constexpr` for values known at compile time.
- Prefer `nullptr` over `NULL` and `0`, and scoped enums (`enum class`) over plain enums.

## Warnings & Static Analysis
- Build with warnings on (`-Wall -Wextra`); treat them as errors where the project already does.
- Run the project’s static analysis (`clang-tidy`, `cppcheck`) and fix findings rather than suppressing them.

## Formatting
- Format with the project’s `clang-format` configuration (`.clang-format`); never hand‑format against it.

## Environment Variables
- Read them with `getenv` or `std::getenv`. Never hard‑code secrets, and document which variables are expected.

## Testing – C / C++ Specifics
- **Framework**: use the one the project already uses (GoogleTest, Catch2, doctest, CTest). Do **not** introduce a new test framework.
- **Directory**: tests live under `tests/`, one file per unit under test where practical.
- **Coverage & speed**: cover most potential issues while keeping the suite fast. Mock external services and hardware; avoid slow I/O.
- **Execution command**: use the project’s own test target, for example `ctest --output-on-failure` or `make test`, exactly as the project runs it.
- Tests pass only when the whole suite succeeds (zero failures, zero errors).

## Build & Package Creation
- **Do not** create a new build system, a `CMakeLists.txt` or package scaffolding unless explicitly requested by the user.
