<div align="center">

<picture>
  <source media="(prefers-color-scheme: dark)" srcset=".github/assets/rook-mascot-dark.gif">
  <img src=".github/assets/rook-mascot-light.gif" alt="rook, the chess-piece mascot" width="150">
</picture>

# homebrew-rook

**The official Homebrew tap for [rook](https://github.com/LambdaTest/rook)** — agent assurance from the terminal.

[![brew-smoke](https://github.com/LambdaTest/homebrew-rook/actions/workflows/brew-smoke.yml/badge.svg?branch=main)](https://github.com/LambdaTest/homebrew-rook/actions/workflows/brew-smoke.yml)
[![test-scripts](https://github.com/LambdaTest/homebrew-rook/actions/workflows/test-scripts.yml/badge.svg?branch=main)](https://github.com/LambdaTest/homebrew-rook/actions/workflows/test-scripts.yml)
[![npm](https://img.shields.io/npm/v/@testmuai/rook?label=rook&color=cb3837)](https://www.npmjs.com/package/@testmuai/rook)

</div>

## Install

```bash
brew install lambdatest/rook/rook
```

Homebrew adds the tap automatically on a fresh installation.

> [!IMPORTANT]
> Install by the full `lambdatest/rook/rook` name, not just `rook`. Homebrew refuses to load a formula from a third-party tap by its short name until the tap is trusted, and naming the tap in full is what satisfies that automatically. Even after tapping, `brew install rook` fails with `Error: Refusing to load formula lambdatest/rook/rook from untrusted tap lambdatest/rook.`

## Upgrade and uninstall

```bash
brew upgrade lambdatest/rook/rook       # or: rook update, which runs this for Homebrew installs (0.1.12+)
brew uninstall lambdatest/rook/rook
brew untap lambdatest/rook              # after uninstalling, to remove the tap as well
```

## What you get

- **A self-contained `rook`.** The formula installs rook's own executable, so nothing on your machine needs Node.
- **The same install everywhere.** arm64 and Intel macOS and x86_64 and arm64 Linux each install that platform's tarball from the rook release, with nothing to compile.
- **Stable releases only.** Pre-release versions of rook are published to npm, not to this tap.

### If you tapped before the formula moved here

Until September 2026 the formula lived in `LambdaTest/rook` itself and was tapped by explicit URL. That clone keeps pulling from the old remote, and its history is unrelated to this repository's, so re-point it and put it on the new history in one go. The installed `rook` is untouched:

```bash
brew tap --custom-remote lambdatest/rook https://github.com/LambdaTest/homebrew-rook
git -C "$(brew --repository lambdatest/rook)" reset --hard origin/main
```

> [!WARNING]
> Two paths that look shorter do not work on Homebrew 6. `brew update` alone after the first command tries to rebase the old history onto the new one and leaves the tap detached mid-rebase. `brew untap --force` uninstalls `rook` before removing the tap.

## Getting help

rook is developed and supported in [LambdaTest/rook](https://github.com/LambdaTest/rook). Report install problems there with [an issue](https://github.com/LambdaTest/rook/issues/new/choose), and include `brew config` and the failing command's output.

## License

This tap (formula and scripts) is [Apache-2.0](LICENSE). The rook CLI it installs is proprietary and governed by the TestMu AI Terms of Service: https://www.testmuai.com/legal/terms-of-service/

<div align="center">
<br>
<sub>Made by <a href="https://www.testmuai.com">TestMu AI</a> (formerly LambdaTest)</sub>
</div>
