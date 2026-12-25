# Hermes Menu Bar

A tiny native macOS menu bar status app for [Hermes Agent](https://github.com/NousResearch/hermes-agent).

It sits in the macOS menu bar, shows whether your local Hermes gateway is healthy, and gives one-click access to the webapp, logs, and gateway restart. Zero dependencies, zero configuration, no changes to Hermes itself.

```
                 ┌───────────────────────────────┐
  menu bar:  ... │ ● Hermes — Running            │
                 │ Gateway API: running v1.1.0   │
                 │ Webapp: running v1.1.0        │
                 │ launchd: running              │
                 │ Profiles (7): default, ...    │
                 │ Checked: 13:00:12             │
                 │ ───────────────────────────── │
                 │ Open Webapp            ⌘O     │
                 │ Open Hermes Folder            │
                 │ Open Gateway Log              │
                 │ Refresh Now            ⌘R     │
                 │ Restart Gateway               │
                 │ ───────────────────────────── │
                 │ Launch at Login               │
                 │ ───────────────────────────── │
                 │ Quit Hermes Menu Bar   ⌘Q     │
                 └───────────────────────────────┘
```

## What it does

- Colored menu bar icon: green (healthy), orange (degraded), red (stopped), gray (checking).
- Checks every 5 seconds:
  - gateway API: `GET http://127.0.0.1:8642/health`
  - webapp: `GET http://127.0.0.1:9120/api/health`
  - launchd job `ai.hermes.gateway` (via `launchctl print`)
- Lists local Hermes profiles (`~/.hermes/profiles/*` + `default` when `~/.hermes/config.yaml` exists).
- Actions:
  - Open Webapp (`⌘O`)
  - Open `~/.hermes` in Finder
  - Open `~/.hermes/logs/gateway.log`
  - Refresh now (`⌘R`)
  - Restart gateway (uses `hermes gateway restart`; falls back to `launchctl kickstart -k gui/<uid>/ai.hermes.gateway` if the CLI is not found)
  - Launch at Login (macOS 13+; uses `SMAppService`)
  - Quit (`⌘Q`)
- CLI diagnostics: `HermesMenuBar --check` prints the probed state and exits 0 when the gateway is OK (1 otherwise). `--version` prints the version.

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

Defaults match a standard Hermes install; override with environment variables if you run on non-default ports or a custom `HERMES_HOME`:

| Variable | Default |
|---|---|
| `HERMES_HOME` | `~/.hermes` |
| `HERMES_MENUBAR_API_URL` | `http://127.0.0.1:8642` |
| `HERMES_MENUBAR_WEBAPP_URL` | `http://127.0.0.1:9120` |

Environment variables can be set for the app via `launchctl setenv` or a wrapper `.app`/launch agent; the defaults need no setup.

## Status semantics

| State | Meaning |
|---|---|
| Running (green) | gateway health OK, webapp health OK, launchd job running (or not observable) |
| Degraded (orange) | some components are down, or the gateway is healthy but the launchd job is not running |
| Stopped (red) | gateway, webapp, and launchd are all down |
| Checking (gray) | first probe still in flight |

If you run Hermes without the webapp or API server enabled, the corresponding line shows down and the overall state is Degraded; this is expected. Contributions for configurable component expectations welcome.

## Uninstall

Quit from the menu, then remove `~/Applications/HermesMenuBar.app` (and turn off Launch at Login first if you enabled it).

## Design notes

- Native AppKit `NSStatusItem`, `NSMenu`, `URLSession`, `Process`; no Electron, no Python runtime, no third-party packages.
- Single Swift source file (`Sources/main.swift`), built into a `.app` bundle by `build.sh` with ad-hoc signing.
- Adapter-friendly: status probes are isolated in `HermesProbe` (`Sources/main.swift`) so a future Hermes Desktop plugin or official menu bar extra can reuse the same checks.

## License

MIT — see [LICENSE](LICENSE).
