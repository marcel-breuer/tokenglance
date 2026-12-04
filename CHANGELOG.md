# Changelog

## Unreleased

### Changed

- Added opt-in Gemini CLI token collection through a loopback-only OTLP receiver that persists allowlisted usage metadata only.
- Added local daily, weekly, and monthly token or estimated-cost budgets with configurable thresholds and pace-aware macOS notifications.
- Added source-linked public model price presets, separate cache-write rates, and visible checked dates for local cost estimates.

## 0.1.22

### Added

- Configured Claude Code telemetry automatically for live collection.

## 0.1.21

### Notes

- No user-facing changes.

## 0.1.20

### Added

- Configured Claude Code telemetry automatically for live collection.

## 0.1.19

### Added

- Added live Claude Code OTLP telemetry collection with allowlisted usage metadata.

## 0.1.18

### Changed

- Documented the current feature set and privacy behavior.

## 0.1.17

### Added

- Added local usage anomaly detection.

## 0.1.16

### Added

- Added Project Usage aggregation and dashboard presentation with privacy-safe
  hashed project metadata, event counts, latest activity, token mix, and local
  cost estimates.

## 0.1.15

### Changed

- Reduced live refresh energy use.

## 0.1.14

### Changed

- Stabilized menu-bar status item identity.

## 0.1.13

### Added

- Added the always-on Usage Strip as the default menu-bar presentation for
  today's total and recent activity.

## 0.1.12

### Added

- Added general AI metadata import support for project fields from CSV and JSON
  sources, while continuing to discard readable paths and raw content.

## 0.1.11

### Added

- Added model efficiency analytics, local cost profiles, report archiving,
  schema drift diagnostics, and refreshed README screenshots.

## 0.1.10

### Added

- Added automatic relaunch when the installed app bundle changes while TokenGlance is running.

## 0.1.9

### Added

- Added Burn Rate and Token Weather indicators for current local usage intensity.

## 0.1.8

### Added

- Added a local weekly Markdown report with trends, peak usage, top models, and cache share.

## 0.1.7

### Added

- Added a selectable tiny menu-bar sparkline for today's token usage.

## 0.1.6

### Changed

- Added a product screenshot and updated the README overview.

## 0.1.5

### Changed

- Simplified the menu-bar status item to show only the token count.

## 0.1.4

### Added

- Added today's token count to the menu-bar status item.

## 0.1.3

### Added

- Added language selection and localized interface labels.

## 0.1.2

### Changed

- Added automatic live refresh so exact local token metadata is imported without pressing refresh manually.
- Replaced Gemini CLI detection with Antigravity CLI detection through `agy`.
- Added a generated macOS app icon.
- Fixed Codex imports for current `event_msg.payload.info` token-count metadata and archived session files.
- Started background collection when the menu-bar item appears instead of waiting for the popover to open.
- Preserved Codex model metadata from session records for token-count events.
- Formatted chart axis labels without scientific notation.
- Limited release packaging and Homebrew publishing to manual release runs.

## 0.1.1

### Changed

- Updated Homebrew and Gatekeeper documentation for Homebrew 6, which no longer accepts `--no-quarantine`.
- Improved GUI-launched collector detection by checking standard Homebrew paths even when the app receives a sparse macOS environment.
- Reworked the menu-bar popover into a compact monitor-style interface with internal overview, settings, and diagnostics modes.
- Added workflow-dispatch release automation that creates the tag and GitHub Release from a supplied semantic version.

## 0.1.0

### Added

- Native SwiftUI menu-bar app shell for Apple Silicon Macs on macOS 14 or newer.
- Local SQLite persistence for normalized token usage metadata.
- Codex CLI local JSONL token metadata parser with cumulative-counter delta handling.
- Claude Code and Gemini CLI local telemetry parsers with synthetic fixtures.
- Dashboard totals, hourly/daily chart, tool filter, model filter, collector status, settings, diagnostics, CSV export support, JSON export support, retention deletion primitives, and local data deletion.
- Release packaging script for an ad-hoc signed `TokenGlance.app`, ZIP archive, and SHA-256 checksum.
- Homebrew Cask template for the personal tap distribution path.

### Known Limitations

- Claude Code live collection requires explicit local OpenTelemetry configuration and is reported as setup-required by default.
- Gemini CLI live collection requires the `gemini` executable and explicit local telemetry configuration with prompt logging disabled.
- Antigravity is detected only as a non-MVP future candidate and is not imported.
