# TokenGlance

[![CI](https://github.com/marcel-breuer/tokenglance/actions/workflows/ci.yml/badge.svg)](https://github.com/marcel-breuer/tokenglance/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/marcel-breuer/tokenglance)](https://github.com/marcel-breuer/tokenglance/releases)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)

A native macOS menu bar app that shows how many tokens your AI coding tools use. It reads token counts from Codex CLI, Claude Code, and Gemini CLI, and imports usage exports from other services.

All data stays on your Mac. TokenGlance stores token metadata only, never prompts, responses, or source code.

![TokenGlance dashboard with token usage, estimated cost, a usage chart, and model efficiency](docs/assets/token-glance-light.png)

<details>
<summary>Dark mode and menu bar</summary>

![TokenGlance dashboard in dark mode](docs/assets/token-glance-dark.png)

![TokenGlance menu bar item with today's estimated cost and the usage popover](docs/assets/token-glance-menu-bar.png)

</details>

The screenshots use synthetic data.

## Features

- Today's tokens and a small activity chart in the menu bar
- Dashboard for today, the last 24 hours, 7 days, and 30 days
- Breakdown by input, output, cache, and reasoning tokens, by model, and by project
- Local cost estimates based on public API prices or your own
- Daily, weekly, and monthly budgets with notifications
- Detection of unusual usage spikes
- Weekly Markdown reports, and CSV and JSON export

The [feature guide](docs/features.md) explains each view. Cost figures are estimates, not invoice or subscription charges.

## Installation

You need macOS 14 Sonoma or newer and a Mac with Apple silicon.

```bash
brew install --cask marcel-breuer/tap/tokenglance
```

To update, run `brew update && brew upgrade --cask tokenglance`. A running app relaunches itself after the update.

You can also download the ZIP from the [releases page](https://github.com/marcel-breuer/tokenglance/releases), verify its SHA-256 checksum, and move `TokenGlance.app` to `/Applications`.

<details>
<summary>macOS blocks the first launch</summary>

Some releases are not notarized by Apple. After verifying the checksum, allow the app under **System Settings > Privacy & Security**, or remove the quarantine attribute for this app only:

```bash
xattr -dr com.apple.quarantine /Applications/TokenGlance.app
```

Do not disable Gatekeeper globally.

</details>

## Supported tools

| Tool | How usage is collected | Setup |
| --- | --- | --- |
| Codex CLI | Local session metadata in `~/.codex`, including past sessions | None |
| Claude Code | Local telemetry receiver, new sessions only | Automatic; restart Claude Code once |
| Gemini CLI | Local telemetry receiver, new sessions only | [Manual](docs/collectors.md#gemini-cli-setup) |
| Antigravity | Detected, but token usage is not available yet | None |
| Other services | [CSV or JSON import](#import-usage-from-other-services) | Select a file |

> [!NOTE]
> If Claude Code has no OpenTelemetry settings, TokenGlance adds four telemetry variables to the `env` block in `~/.claude/settings.json`. Existing telemetry settings are not changed. See the [collector guide](docs/collectors.md#claude-code-setup).

Telemetry is received only while TokenGlance is running.

### Import usage from other services

Use the import button in the dashboard to load usage from ChatGPT, Claude, Gemini, or the OpenAI, Anthropic, and Google AI APIs. The file must be UTF-8 CSV or JSON:

```csv
timestamp,tool,provider,model,input_tokens,output_tokens,cached_input_tokens,cache_creation_tokens,reasoning_tokens,other_tokens,total_tokens
2026-06-29T08:00:00Z,ChatGPT,openai,gpt-4o,120,40,10,0,0,0,170
```

JSON files can contain an array of events or an object with an `events` array. To group usage by project, add a `project`, `project_id`, `workspace`, `cwd`, or `working_directory` field.

## Privacy

- There is no account, backend, analytics, or telemetry upload.
- TokenGlance does not access credentials, browser data, shell history, the clipboard, or private provider APIs.
- Text found next to token metadata is discarded and never stored.
- Project names and paths are stored only as salted hashes.
- Data is stored in `~/Library/Application Support/TokenGlance/`. Deleting it in the app does not change files that belong to other tools.

See [PRIVACY.md](PRIVACY.md) and the [threat model](docs/threat-model.md).

## Development

You need Xcode with the macOS SDK.

```bash
swift build
swift test
./scripts/package-release.sh 0.1.0
swift scripts/render-readme-screenshots.swift   # update the README screenshots
```

Technical details are in the docs on [collectors](docs/collectors.md), the [data model](docs/data-model.md), [performance](docs/performance-baseline.md), and [releases](docs/releasing.md).

## Contributing

Ideas for further work include more export formats, import templates for provider exports, and collectors for other tools. New collectors need a documented local data source. Read [CONTRIBUTING.md](CONTRIBUTING.md) before you open a pull request.

## License

[MIT](LICENSE)
