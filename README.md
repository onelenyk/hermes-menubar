# Hermes Menu Bar

[![CI](https://github.com/onelenyk/hermes-menubar/actions/workflows/ci.yml/badge.svg)](https://github.com/onelenyk/hermes-menubar/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

A tiny native macOS menu bar status app for [Hermes Agent](https://github.com/NousResearch/hermes-agent).

It sits in the macOS menu bar, shows whether your local Hermes gateway is healthy, and gives one-click access to the webapp, logs, profiles, and gateway restart. Zero dependencies, zero configuration, no changes to Hermes itself.

![Menu bar status states](docs/states-preview.png)

```
                 ┌───────────────────────────────┐
  menu bar:  ... │ ● Hermes — Running            │
                 │ Gateway API: running v1.1.0   │
                 │ Webapp: running v1.1.0        │
                 │ launchd: running              │
                 │ Profiles (7)             ▸    │
                 │ Checked: 13:00:12             │
                 │ ───────────────────────────── │
                 │ Open Webapp            ⌘O     │
                 │ Open Hermes Folder            │
                 │ Open Gateway Log              │
                 │ Copy Status                   │
                 │ Refresh Now            ⌘R     │
                 │ Restart Gateway               │
                 │ ───────────────────────────── │
                 │ Launch at Login               │
                 │ ───────────────────────────── │
                 │ Quit Hermes Menu Bar   ⌘Q     │
                 └───────────────────────────────┘
```

## What it does

- Menu bar icon is a monochrome **H** monogram (adapts to light/dark menu bar) with a status badge: filled green dot (online/healthy), filled orange dot (degraded), red dot with slash (offline/stopped), gray ring (checking).
- Checks every 5 seconds:
  - gateway API: `GET http://127.0.0.1:8642/health`
  - webapp: `GET http://127.0.0.1:9120/api/health`
  - launchd job `ai.hermes.gateway` (via `launchctl print`)
- Lists local Hermes profiles (`~/.hermes/profiles/*` + `default` when `~/.hermes/config.yaml` exists) in a submenu; clicking a profile opens its folder.
- Actions:
  - Open Webapp (`⌘O`) — runs `hermes webapp --no-open` and opens the one-use launch link so the new browser tab is signed in (Hermes Webapp keeps its credential in tab sessionStorage; opening bare `http://127.0.0.1:9120` shows the sign-in screen)
  - Open `~/.hermes` in Finder
  - Open `~/.hermes/logs/gateway.log`
  - Copy Status (plain-text summary for bug reports)
  - Refresh now (`⌘R`)
  - Restart gateway (uses `hermes gateway restart`; falls back to `launchctl kickstart -k gui/<uid>/<label>` if the CLI is not found)
  - Launch at Login (macOS 13+; uses `SMAppService`)
  - Quit (`⌘Q`)
- CLI diagnostics:
  - `HermesMenuBar --check` — human-readable probe output, exits 0 when the gateway is OK (1 otherwise).
  - `HermesMenuBar --json` — the same snapshot as JSON for scripts/dashboards.
  - `HermesMenuBar --version`.

It is a read-only observer plus explicit user actions: it never sends prompts, never touches sessions, never reads `.env` or credentials.

## Requirements

- macOS 13 or newer (Apple Silicon or Intel)
- Xcode Command Line Tools (`swiftc`) to build from source
- Hermes gateway running locally on the standard ports (8642 API, 9120 webapp). The app is independent from Hermes Desktop and works with a CLI/launchd-only install.

## Build & install

```sh
git clone https://github.com/onelenyk/hermes-menubar.git
cd hermes-menubar
./build.sh                 # builds dist/HermesMenuBar.app
./install.sh               # copies to ~/Applications and prints how to open
open ~/Applications/HermesMenuBar.app
```

`./install.sh /Applications` installs into `/Applications` instead.

To start automatically, open the menu and toggle **Launch at Login** (macOS may ask you to approve a background item in System Settings → General → Login Items).

## Configuration (optional)

Defaults match a standard Hermes install; override with environment variables if you run on non-default ports, a custom `HERMES_HOME`, or a custom launchd label:

| Variable | Default |
|---|---|
| `HERMES_HOME` | `~/.hermes` |
| `HERMES_MENUBAR_API_URL` | `http://127.0.0.1:8642` |
| `HERMES_MENUBAR_WEBAPP_URL` | `http://127.0.0.1:9120` |
| `HERMES_MENUBAR_LAUNCHD_LABEL` | `ai.hermes.gateway` |

Environment variables can be set for the app via `launchctl setenv` or a wrapper `.app`/launch agent; the defaults need no setup.

## Status semantics

| State | Meaning |
|---|---|
| Running (H + green dot) | gateway health OK, webapp health OK, launchd job running (or not observable) |
| Degraded (H + orange dot) | some components are down, or the gateway is healthy but the launchd job is not running |
| Stopped (H + red dot with slash) | gateway, webapp, and launchd are all down |
| Checking (H + gray ring) | first probe still in flight |

If you run Hermes without the webapp or API server enabled, the corresponding line shows down and the overall state is Degraded; this is expected. Contributions for configurable component expectations welcome.

## Development

```sh
./build.sh            # build dist/HermesMenuBar.app
./tests/test_check.sh # build + mock HTTP server tests for --check/--json
```

The whole app is one Swift file (`Sources/main.swift`); status probes are isolated in `HermesProbe` so a future Hermes Desktop plugin or official menu bar extra can reuse the same checks. CI runs the build and mock-server tests on macOS and uploads the built `.app` zip as an artifact.

## Uninstall

Quit from the menu, then remove `~/Applications/HermesMenuBar.app` (and turn off Launch at Login first if you enabled it).

## Design notes

- Native AppKit `NSStatusItem`, `NSMenu`, `URLSession`, `Process`; no Electron, no Python runtime, no third-party packages.
- Status icon is drawn in code (`StatusIcon.makeImage`) as a monochrome H monogram plus a colored badge; `HermesMenuBar --render-preview docs/states-preview.png` regenerates the preview sheet from the same drawing code.
- Built into an ad-hoc-signed `.app` bundle by `build.sh`; app icon in `Resources/AppIcon.icns`.
- `--check`/`--json` exit codes are based on gateway health; `launchd` is reported as an additional signal (a healthy gateway without launchd shows `degraded`).

## License

MIT — see [LICENSE](LICENSE).
