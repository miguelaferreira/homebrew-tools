# Tools Tap

This repo contains a collection of homebrew formulas to install tools I make.

## How do I install these formulae?

`brew install miguelaferreira/tools/<formula>`

Or `brew tap miguelaferreira/tools` and then `brew install <formula>`.

## Formulae

### devex

[`devex`](https://github.com/miguelaferreira/devex-cli) ([docs](https://miguelaferreira.gitbook.io/devex/devex-cli/overview)) is available in two flavours. Both install a `devex` executable, so only one can be installed at a time.

| Formula | What you get | Platforms |
| --- | --- | --- |
| `devex-cli` | Native executable from the GitHub release. Fast start-up, no Java needed. | macOS arm64 (Apple Silicon), Linux amd64, Linux arm64 |
| `devex-cli-jdk` | JVM build compiled from source and run on `openjdk@25` (installed as a dependency). | Anywhere Homebrew runs, including Intel Macs |

Which one to choose:

- Prefer `devex-cli`. It installs in seconds from the pre-built release binary.
- Use `devex-cli-jdk` on **Intel Macs**: there is no native macOS Intel binary, and `devex-cli` is disabled there with a message pointing to this formula.
- `devex-cli-jdk` also supports `--HEAD` to build the latest `main` of devex-cli.

```sh
brew install miguelaferreira/tools/devex-cli        # native
brew install miguelaferreira/tools/devex-cli-jdk    # JVM (Intel Macs, or if you prefer a JVM build)
```

Switching between them: `brew uninstall <current> && brew install <other>`.

### gitlab-clone

[`gitlab-clone`](https://github.com/miguelaferreira/gitlab-clone) clones complete GitLab groups.

## Maintaining the formulae

### Releasing a new devex version

The devex-cli release workflow (`create-release.yaml`, job `brew_tap_update`) runs
`scripts/update-formula.sh <version>` in a checkout of this repo and opens a pull request.
The same can be done by hand:

```sh
scripts/update-formula.sh 1.2.13    # or v1.2.13
git diff
```

The script reads the `.sha256sum` assets of the release for the three native binaries
(`devex-cli.rb`), computes the checksum of the source archive (`devex-cli-jdk.rb`), and updates
the versions and `sha256` lines. It fails if a release asset or an expected formula line is
missing, or if nothing changes. It never touches `gitlab-clone.rb`.

### Testing

```sh
scripts/test-formulas.sh                 # style, audit --strict --online, install, brew test, uninstall
scripts/test-formulas.sh --offline devex-cli
```

CI (`.github/workflows/tests.yml`) runs `brew style` and `brew audit --strict --online` on the tap,
then installs and tests the devex formulae on Linux amd64 and macOS arm64.

Do not commit release archives (`*.tar.gz` and friends are git-ignored).

## Documentation

`brew help`, `man brew` or check [Homebrew's documentation](https://docs.brew.sh).
