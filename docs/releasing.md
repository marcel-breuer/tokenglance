# Releasing

## Local package

The release script builds an optimized ARM64 app, signs it, verifies the app
bundle, creates a ZIP, and writes a SHA-256 checksum:

```bash
./scripts/package-release.sh 0.1.1
```

Artifacts:

- `dist/TokenGlance.app`
- `dist/TokenGlance-0.1.1-arm64.zip`
- `dist/TokenGlance-0.1.1-arm64.zip.sha256`

## GitHub release and Homebrew tap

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

## Signing and notarization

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

## Official Homebrew listing

TokenGlance is not listed on brew.sh/formulae.brew.sh yet because those pages
index the official Homebrew taps. To appear there, TokenGlance must be accepted
into `Homebrew/homebrew-cask`.

Before submitting, the app should launch with Gatekeeper enabled on supported
macOS versions, meet Homebrew's notability expectations for new, self-submitted
casks, and pass Homebrew Cask audit. Until then, the public tap remains the
supported distribution channel for external users.
