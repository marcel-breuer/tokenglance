# TokenGlance

Private AI usage monitoring for the macOS menu bar.

TokenGlance is a native, local-first macOS app for understanding how intensely
your AI tools are working. It imports verified local or user-provided token metadata,
keeps everything on your machine, and turns raw usage into a compact activity
monitor: menu-bar totals, sparkline, burn rate, Token Weather, model efficiency,
weekly reports, and collector health.

TokenGlance does not read prompts, responses, source code, shell history,
browser data, credentials, cookies, or private provider APIs.

## Screenshots

These product previews are rendered from deterministic synthetic usage data only.

### Light dashboard

![TokenGlance dashboard in light mode with synthetic token usage, estimated cost, usage chart, and model efficiency](docs/assets/token-glance-light.png)

### Dark dashboard

![TokenGlance dashboard in dark mode with synthetic token usage, estimated cost, usage chart, and model efficiency](docs/assets/token-glance-dark.png)

### Menu bar

![TokenGlance menu bar showing today's synthetic estimated cost and the usage popover](docs/assets/token-glance-menu-bar.png)

## Highlights

- Native macOS menu-bar monitor with live refresh and automatic relaunch after
  app updates.
- Always-on menu-bar Usage Strip with a compact sparkline, weather color, and
  today's token total visible without opening the dashboard.
- Local anomaly detection that highlights unusual hourly or daily token spikes
  against recent usage history.
- Daily, weekly, or monthly token and estimated-cost budgets with pace-aware
  macOS notifications.
- Tooltip details for peak hour, top model, cache share, burn rate, and
  projected daily usage.
- Token Weather for current usage intensity: calm, active, or stormy.
- Dashboard for today, last 24 hours, last 7 days, and last 30 days.
- Breakdown by input, output, cache, and reasoning tokens where available.
- Model Efficiency view with average tokens per event, cache share, reasoning
  share, and optional local cost estimates from editable profiles or bundled,
  source-linked API price presets.
- Project Usage view grouped by locally hashed project metadata, with event
  counts, latest activity, and optional local cost estimates.
- Local cost profiles for private, user-defined model price estimates.
- Weekly Markdown report archive under local Application Support storage.
- Schema Drift Radar to flag local metadata that exists but no longer matches a
  supported parser shape.
- Collector diagnostics for supported local tools.
- Manual CSV/JSON metadata import for ChatGPT, Claude, Gemini, and provider API
  usage exports.
- CSV and JSON export of normalized usage metadata.
- Local-only storage with no account, backend, analytics, or telemetry.

The current feature set is described in more detail in
[`docs/features.md`](docs/features.md), including the privacy model for
project-level aggregation and the workflow for importing external metadata.
The data flow, schema recovery policy, and reproducible storage/performance
baseline are documented in
[`docs/performance-baseline.md`](docs/performance-baseline.md).

## Requirements

- macOS 14 Sonoma or newer
- Apple Silicon
- Supported local tool metadata; TokenGlance never estimates from prompt text

## Installation

Install from the public Homebrew tap:

```bash
brew install --cask marcel-breuer/tap/tokenglance
```

Or tap once, then install by cask name:

```bash
brew tap marcel-breuer/tap
brew install --cask tokenglance
```

After tapping, TokenGlance is discoverable through Homebrew search:

```bash
brew search tokenglance
```

Upgrade an existing Homebrew installation:

```bash
brew update
brew upgrade --cask tokenglance
```

If TokenGlance is running during an app-bundle update, the app detects the
installed bundle version change and relaunches itself automatically.

Some releases may be ad-hoc signed rather than Developer ID signed and notarized.
Homebrew 6 no longer accepts the old `--no-quarantine` install option. If macOS
blocks the first launch, approve TokenGlance in System Settings > Privacy &
Security or remove the quarantine attribute for this app only:

```bash
xattr -dr com.apple.quarantine /Applications/TokenGlance.app
```

Do not globally disable Gatekeeper. Verify the published SHA-256 checksum before
installing.

## Supported Tools

| Tool | Detection | Historical import | Live updates | Token categories | Accuracy | Setup required |
| ---- | --------- | ----------------- | ------------ | ---------------- | -------- | -------------- |
| Codex CLI | Yes | Yes, from verified local JSONL token metadata | Reconciliation | input, output, cached input, reasoning, total when present | Exact | No |
| Claude Code | Yes | No by default | Telemetry parser available | input, output, cache read, cache creation | Exact when telemetry is configured | Yes |
| Gemini CLI | Yes | No by default | Local OpenTelemetry metrics receiver | input, output, cached input, reasoning where emitted | Exact for allowlisted token metrics | Yes |
| Antigravity | Yes, via `agy --version` | Not yet | Not yet | Not yet verified | Unavailable until a documented local token metadata source is verified | Yes |
| Manual import | User-selected CSV/JSON file | Yes | On demand | input, output, cached input, cache creation, reasoning, other, total | Exact for user-provided metadata | No |

Codex usage is imported from local token-count metadata in:

```text
~/.codex/sessions/
~/.codex/archived_sessions/
```

Gemini CLI collection uses its documented OpenTelemetry metrics and a local
loopback receiver. Setup must disable prompt logging and traces. The receiver
keeps only token counts, model, category, and timestamp before writing to disk;
it drops all other telemetry attributes. Antigravity is detected safely, but
TokenGlance does not read Antigravity conversations, logs, browser-style storage,
or credentials until a documented local token metadata source is verified.

Manual import is the supported path for broader AI usage today. TokenGlance can
ingest metadata rows for ChatGPT, Claude, Gemini, OpenAI API, Anthropic API, and
Google AI API without reading browser profiles, app databases, provider accounts,
cookies, or private APIs.

### Manual Usage Import

Use the import button in the dashboard to select a UTF-8 CSV or JSON file with
usage metadata. CSV headers can include:

```csv
timestamp,tool,provider,model,input_tokens,output_tokens,cached_input_tokens,cache_creation_tokens,reasoning_tokens,other_tokens,total_tokens
2026-06-29T08:00:00Z,ChatGPT,openai,gpt-4o,120,40,10,0,0,0,170
2026-06-29T09:00:00Z,Claude,anthropic,claude-3.7-sonnet,90,55,0,0,12,0,157
2026-06-29T10:00:00Z,Gemini,google,gemini-2.5-pro,80,60,5,0,20,0,165
```

JSON can be either an array of event objects or an object with an `events` array.
Only metadata fields are normalized. Raw fields such as prompts, responses,
messages, content, or source text are ignored and are never written to
TokenGlance's database.

Project metadata can be supplied through `project`, `project_id`, `workspace`,
`cwd`, or `working_directory` fields. TokenGlance hashes these values locally;
the readable project name or path is never stored.

## Privacy

All processing is local. TokenGlance does not upload usage data and does not
read credentials, browser data, shell history, clipboard contents, prompts,
responses, source code, cookies, or private provider APIs. Raw content
encountered near metadata is discarded and never persisted.

Data is stored under:

```text
~/Library/Application Support/TokenGlance/
```

Deleting local usage data removes TokenGlance's database records and collector
cursors; it never modifies source files belonging to external tools.

Weekly reports and settings, including local cost profiles, are stored only in
TokenGlance's Application Support directory.

## Local Analytics

TokenGlance is built around metadata-only insight:

- **Burn Rate**: current last-hour token velocity.
- **Token Weather**: a compact state for local AI activity intensity.
- **Model Efficiency**: model-level token totals, average event size, cache
  share, reasoning share, and optional cost estimates.
- **Project Usage**: usage grouped by locally hashed project metadata, with
  stable privacy-safe labels and optional cost totals.
- **Anomaly Detection**: unusual hourly or daily token spikes compared with
  recent local usage buckets, without reading prompts or responses.
- **Cost Profiles**: local user-defined model pricing; no billing API or cloud
  account required. Optional bundled API price presets include source links and
  a checked date; estimates are not actual subscription or invoice charges.
- **Budgets**: local token or estimated-cost limits for daily, weekly, and
  monthly periods, with threshold and pace-based macOS notifications.
- **Weekly Reports**: Markdown reports with trends, peak hour, top models, cache
  share, and token mix, archived locally.
- **Schema Drift Radar**: diagnostics for local metadata records that are present
  but no longer match a supported parser.
- **Manual AI Import**: bring your own ChatGPT, Claude, Gemini, or provider API
  token exports into the same local analytics surface.

### Project Usage

Open the Project Usage section in the dashboard to compare token activity by
project, workspace, or working directory. The view follows the selected period,
tool, and model filters and shows event count, latest activity, token mix, and
optional local cost estimates for each group.

Project grouping is privacy-safe by design: TokenGlance hashes supported project
metadata locally with a per-installation salt. It never stores or displays the
original path, workspace name, repository name, or project identifier.

## Manual Installation

1. Download `TokenGlance-<version>-arm64.zip` from the official GitHub release.
2. Verify the published SHA-256 checksum.
3. Extract `TokenGlance.app`.
4. Move it to `/Applications`.
5. Open it and approve the launch in macOS Privacy & Security if Gatekeeper
   blocks the first launch.

## Development

```bash
swift build
swift test
./scripts/package-release.sh 0.1.1
```

Regenerate README screenshots:

```bash
swift scripts/render-readme-screenshots.swift
```

Docker is preferred when available, but this repository is a native macOS app and
requires the local macOS SDK/Xcode toolchain for build, test, and packaging.

## Release

The release script builds an optimized ARM64 app, signs it, verifies the app
bundle, creates a ZIP, and writes a SHA-256 checksum:

```bash
./scripts/package-release.sh 0.1.1
```

Artifacts:

- `dist/TokenGlance.app`
- `dist/TokenGlance-0.1.1-arm64.zip`
- `dist/TokenGlance-0.1.1-arm64.zip.sha256`

The GitHub release workflow automatically publishes a patch release when app
sources or release packaging change on `main`. It increments the latest `vX.Y.Z`
tag, builds and publishes the release, then updates the Homebrew cask. It can
also be started manually from the Actions tab with an explicit semantic version.
Configure `HOMEBREW_TAP_TOKEN` as a repository secret with write access to the
tap repository. The workflow defaults to
`marcel-breuer/homebrew-tap`; set the repository variable
`HOMEBREW_TAP_REPOSITORY` to override it.

The tap's `Casks/tokenglance.rb` is the authoritative cask definition. Releases
update only its version and SHA-256, preserving tap-side cask metadata. The
repository copy is not used to publish the tap cask.

Developer ID signing and notarization are optional for local development but
required before submitting TokenGlance to the official Homebrew Cask tap. To
produce a Gatekeeper-accepted release in CI, configure these repository secrets:

- `DEVELOPER_ID_CERTIFICATE_BASE64`: base64-encoded `.p12` Developer ID
  Application certificate.
- `DEVELOPER_ID_CERTIFICATE_PASSWORD`: password for the `.p12` certificate.
- `DEVELOPER_ID_APPLICATION`: exact codesign identity, for example
  `Developer ID Application: Example Name (TEAMID)`.
- `KEYCHAIN_PASSWORD`: temporary CI keychain password.
- `APPLE_ID`: Apple ID used for notarization.
- `APPLE_TEAM_ID`: Apple Developer Team ID.
- `APPLE_APP_SPECIFIC_PASSWORD`: app-specific password for notarization.

With those secrets present, `./scripts/package-release.sh` signs with the
Developer ID identity, submits the ZIP to Apple notarization, staples the app,
verifies it with Gatekeeper, and regenerates the final ZIP/checksum.

## Official Homebrew Listing

TokenGlance is not listed on brew.sh/formulae.brew.sh yet because those pages
index the official Homebrew taps. To appear there, TokenGlance must be accepted
into `Homebrew/homebrew-cask`.

Before submitting, the app should launch with Gatekeeper enabled on supported
macOS versions, meet Homebrew's notability expectations for new, self-submitted
casks, and pass Homebrew Cask audit. Until then, the public tap remains the
supported distribution channel for external users.

## Roadmap

- User-approved Claude Code telemetry setup helper.
- User-approved Antigravity token metadata setup when a documented local source
  is verified.
- Import templates for popular provider billing and usage exports.
- More local report export formats.
- Optional budget thresholds and local notifications.
- Additional collectors only after documented local metadata sources are
  verified.

## License

MIT
