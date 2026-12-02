# JavaScript / TypeScript‑Specific Rules

Scope: applies when `~/.config/opencode/AGENTS.md` routes to this file, that is, when the repository contains JavaScript or TypeScript code (`*.js`, `*.jsx`, `*.ts`, `*.tsx`, `*.mjs`, `*.cjs`).
These rules are mandatory and have the same authority as `~/.config/opencode/AGENTS.md`. If a user request conflicts with them, ask for clarification and default to these rules.

## Runtime & Dependencies
- **Always** use the repository’s pinned Node.js version (`.nvmrc`, `.node-version`, or `package.json` → `engines`). Never rely on a globally installed Node.js.
- Run tools from the project, never globally: `npx --no-install <tool>` or `node_modules/.bin/<tool>`.
- **Keep the lockfile in sync** with `package.json` (`package-lock.json`, `pnpm-lock.yaml`, `yarn.lock` or `bun.lockb`), and never edit it by hand.
- Do **not** add or upgrade a dependency without need. Prefer the standard library and existing dependencies.

## Typing (Strictest Possible)
- TypeScript is mandatory for new code; do **not** write plain `.js` unless the project is entirely untyped.
- Keep `strict` on. Never use `any`: use `unknown` and narrow it. Never silence the compiler with `@ts-ignore` or `@ts-expect-error`.
- Make every function signature explicit, including return types on exported functions.
- Prefer `type` aliases and `interface` over `enum`; model closed sets as unions of string literals.
- Avoid the non‑null assertion `!` and unchecked casts; handle `null` and `undefined` explicitly.

## Modules & Imports
- Follow the module system already in use (ESM or CommonJS); never mix the two in one package.
- Prefer named exports over default exports, and follow the project’s import-path convention (aliases over long relative chains).

## Formatting & Linting
- Use the project’s formatter and linter (Prettier, ESLint, Biome) and run them on every change; never hand‑format against the tool.
- Fix a lint finding instead of disabling the rule with an inline comment.

## Environment Variables
- Never hard‑code secrets. Read them from `process.env` (Node.js) or `import.meta.env` (bundlers), and document which variables are expected.
- Validate required variables at startup and fail loudly when one is missing.

## Testing – JavaScript / TypeScript Specifics
- **Framework**: use the one the project already uses (`node:test`, Vitest, Jest). Do **not** introduce a new test framework.
- **Directory**: follow the existing convention, either `*.test.ts` next to the code or a `tests/` folder at the repository root.
- **Coverage & speed**: cover most potential issues while keeping the suite fast. Mock network, filesystem and timers; avoid real I/O.
- **Execution command**: use the project’s own script, for example `npm test` or `npx --no-install vitest run`, exactly as the project runs it.
- Tests pass only when the whole suite succeeds (zero failures, zero errors).

## Package Creation
- **Do not** create a new `package.json`, scaffold a project, or add a bundler unless explicitly requested by the user.
