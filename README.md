# homebrew-tap
Homebrew tap for installing Palette CLI with the brew command. (OPS-12906)

## Install

```shell
brew tap spectrocloud/tap
brew install palette
```

Or in one step: `brew install spectrocloud/tap/palette`.

Upgrade to the newest pinned release with `brew update && brew upgrade palette`.

Currently published for macOS on Apple Silicon (darwin-arm64), which Palette
CLI ships from v4.10.0 onwards.

## How new releases reach the formula

Releases live at `https://software.spectrocloud.com/palette-cli/v<version>/darwin-arm64/cli/palette`.
The bucket can't be listed and publishes no "latest" pointer or checksum, so the
[Bump Palette CLI](.github/workflows/bump-palette.yml) workflow finds and pins new
releases itself:

1. **Detect (every 5 minutes, Linux).** [`.github/scripts/bump-palette.sh --detect`](.github/scripts/bump-palette.sh)
   sends `HEAD` requests for versions newer than the formula's: up to 10 patches past
   the current one, and patches 0–20 of the next 3 minors and the next major. It repeats
   from the newest hit. This takes a few seconds and downloads nothing.
2. **Gate.** If a newer version exists and no `bump-palette-<version>` branch exists yet,
   the bump job starts. Otherwise the run ends, so an open bump PR isn't rebuilt every 5 minutes.
3. **Bump (Linux).** It downloads the binary, refuses anything that isn't a Mach-O arm64
   executable, computes its sha256, rewrites `url` and `sha256` in `Formula/palette.rb`,
   and runs `ruby -c` and `brew style`. No macOS runner is used, so the darwin-arm64 binary
   isn't installed or run in CI: the bump PR asks the reviewer to run
   `brew install --formula ./Formula/palette.rb && brew test palette` on an Apple Silicon Mac.
4. **PR.** It opens a PR `palette <version>`. Merging it publishes the release to
   `brew upgrade palette`.

A new release is picked up within about 5 minutes of upload. GitHub can start scheduled runs
a few minutes late under load.

Other ways to trigger it:

- **By hand:** Actions → Bump Palette CLI → Run workflow (optionally enter a version, e.g. `4.11.4`).
- **From the release pipeline** (no waiting for the schedule):
  `gh api repos/<owner>/homebrew-tap/dispatches -f event_type=palette-cli-release -f 'client_payload[version]=4.11.4'`
- **Locally:** `.github/scripts/bump-palette.sh --detect` to check, `.github/scripts/bump-palette.sh [VERSION]` to update.

A version outside the detection windows (e.g. a new minor whose first build is past .20) needs
to be passed explicitly.

Before it runs:

- The workflow must be on the default branch; GitHub runs schedules only from there.
- The bump branch and PR are created with a GitHub App token read from Vault
  (`vault.prism.spectrocloud.com`, JWT role `spadex-sc-ent-homebrew-tap-spectrocloud-public`,
  secret `spadex-sc-ent/token/homebrew-tap-spectrocloud-public`) through GitHub OIDC.
  The App needs Contents and Pull requests write access on this repository. Because
  `GITHUB_TOKEN` is not used for writing, no "Read and write permissions" or "Allow GitHub
  Actions to create and approve pull requests" setting is needed, and the bump PR triggers
  the Test formula workflow. Forks stop after detection: the Vault role trusts only this repository.
- GitHub turns off schedules in public repos after 60 days without repository activity;
  re-enable it from the Actions tab if that happens.

Validate a hand edit with `brew style Formula/palette.rb` and
`brew audit --strict --online spectrocloud/tap/palette`.
