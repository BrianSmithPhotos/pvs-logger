# CLAUDE.md

Project: log PVS6 solar data from the home LAN to a Synology NAS.

## How to work here

- Simple, incremental steps. Prove each step works before the next.
- Follow docs/PLAN.md in order. Do not jump ahead.
- When something fails, find and prove the root cause before changing code.
  No workarounds, no guessing.
- Do not over-engineer or program defensively. Catch exceptions only where needed.
- Short modules and functions, clear names, concise docstrings.
- No emojis in code, print output or logs.
- Keep README.md concise.

## Tooling

- Python package manager is `uv`: `uv add x`, `uv run x`. Never pip or python3 directly.
- Use the latest library APIs. Check current docs rather than recalling them.
- Primary library: `pypvs` (official SunStrong client). Fall back to plain
  HTTP (`httpx`) only if pypvs cannot do what is needed.

## Secrets

- `PVS_HOST` and `PVS_SN` live in `.env`, which is git-ignored.
- Never commit the serial number or print the password.

## The PVS6

- Be gentle: never poll faster than every few seconds. Default interval is 60 s.
- Read only. Never call `vars?set=...`.
- The PVS uses a self-signed TLS certificate.
- API notes: docs/LOCAL_API.md
