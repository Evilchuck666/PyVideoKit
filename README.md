# 🎬 PyVideoKit

![Platform](https://img.shields.io/badge/platform-GNU%2FLinux%20%7C%20Windows%20%7C%20macOS-blue)
![Python](https://img.shields.io/badge/python-%3E%3D3.10-blue)
![Requires](https://img.shields.io/badge/requires-FFmpeg%2C%20SoX-blue)
[![License](https://img.shields.io/badge/license-GPLv3-green)](LICENSE)
[![Latest release](https://img.shields.io/github/v/release/Evilchuck666/PyVideoKit?label=download&sort=semver)](https://github.com/Evilchuck666/PyVideoKit/releases/latest)
[![Build and tests](https://github.com/Evilchuck666/PyVideoKit/actions/workflows/release.yaml/badge.svg?branch=main)](https://github.com/Evilchuck666/PyVideoKit/actions/workflows/release.yaml)

**One toolkit. Three ways to work.**

PyVideoKit trims, fades, converts and gives a VHS look to your videos. Use it
from Python code, from the command line or from a drag-and-drop desktop app,
on GNU/Linux, Windows or macOS.

🌐 **Website:** https://evilchuck666.github.io/PyVideoKit/

<!-- SCREENSHOTS:START -->
## 📸 Screenshots

![PyVideoKit-GUI after an FFV1 conversion](site/assets/screenshots/desktop-app.png)

The desktop app after an FFV1 conversion.

<details>
<summary>More screenshots</summary>

![PyVideoKit-GUI after a trim](site/assets/screenshots/trim.png)

The desktop app after a trim.

![pvk help and a two-second trim](site/assets/screenshots/commands.png)

The command line: `pvk` help and a two-second trim.

![PyVideoKit-Libs Python example](site/assets/screenshots/python-example.png)

Using PyVideoKit-Libs from Python.

</details>

<!-- SCREENSHOTS:END -->

## ✨ Features

- 📚 **[PyVideoKit-Libs](https://github.com/Evilchuck666/PyVideoKit/tree/main/packages/libs)** — Core Python library. All video processing functions are built on top of FFmpeg, FFprobe, and SoX. Base dependency for the other packages.
- 💻 **[PyVideoKit-CLI](https://github.com/Evilchuck666/PyVideoKit/tree/main/packages/cli)** — Command-line interface built on PyVideoKit-Libs. Each operation is exposed as a standalone command (`pvk`, `trim-video`, `fade-video`, etc.).
- 🖥️ **[PyVideoKit-GUI](https://github.com/Evilchuck666/PyVideoKit/tree/main/packages/gui)** — PySide6 desktop GUI. Tabbed interface with drag-and-drop input, batch processing for Convert/VHS/Extract Audio/YouTube.
- 🏗️ **[arch/](arch)** — PKGBUILD for Arch Linux. Builds `python-pyvideokit-libs`, `python-pyvideokit-cli`, `python-pyvideokit-gui` and the `python-pyvideokit` meta-package. Mirrors the [AUR package base](https://aur.archlinux.org/pkgbase/pyvideokit).

## 📥 Download

### ⚡ Quick install

One command installs the latest PyVideoKit (the library, the command line and
the desktop app) and adds it to your application menu.

**GNU/Linux and macOS**, in a terminal:

```bash
curl -fsSL https://evilchuck666.github.io/PyVideoKit/install.sh | sh
# or: wget -qO- https://evilchuck666.github.io/PyVideoKit/install.sh | sh
```

**Windows**, in PowerShell:

```powershell
irm https://evilchuck666.github.io/PyVideoKit/install.ps1 | iex
```

What the scripts install:

- **Arch Linux and derivatives:** the `python-pyvideokit` AUR package, with
  your AUR helper (paru, yay, pikaur or trizen) or with `makepkg`. Pacman
  installs FFmpeg and SoX too.
- **Other GNU/Linux distributions:** the PyPI packages with
  [uv](https://docs.astral.sh/uv/), which also provides Python 3.13, plus a
  menu entry.
- **macOS:** the PyPI packages with uv, on a native Python for Intel or Apple
  Silicon, plus `PyVideoKit.app` in your `Applications` folder.
- **Windows:** the PyPI packages with uv, plus shortcuts in the Start menu and
  on the desktop.

Outside Arch Linux, install FFmpeg and SoX yourself: if they are missing, the
script tells you how. Run the command again to update. You can read
[install.sh](site/install.sh) and [install.ps1](site/install.ps1) before
running them.

### 📦 Manual download

To install PyVideoKit yourself, pick a channel:

| Channel | Package |
| --- | --- |
| Arch Linux (AUR) | [python-pyvideokit](https://aur.archlinux.org/pkgbase/pyvideokit) |
| PyPI | [PyVideoKit](https://pypi.org/project/PyVideoKit/) |
| GitHub release | Wheels (v0.4.4): [PyVideoKit](https://github.com/Evilchuck666/PyVideoKit/releases/download/v0.4.4/pyvideokit-0.4.4-py3-none-any.whl) · [Libs](https://github.com/Evilchuck666/PyVideoKit/releases/download/v0.4.4/pyvideokit_libs-0.4.4-py3-none-any.whl) · [CLI](https://github.com/Evilchuck666/PyVideoKit/releases/download/v0.4.4/pyvideokit_cli-0.4.4-py3-none-any.whl) · [GUI](https://github.com/Evilchuck666/PyVideoKit/releases/download/v0.4.4/pyvideokit_gui-0.4.4-py3-none-any.whl) · [All downloads](https://github.com/Evilchuck666/PyVideoKit/releases/latest) |

[Release notes](https://github.com/Evilchuck666/PyVideoKit/releases/latest) · [SHA256SUMS.txt](https://github.com/Evilchuck666/PyVideoKit/releases/latest/download/SHA256SUMS.txt)

### 🏹 Arch Linux (AUR)

Install all three packages at once with the meta-package:

```bash
yay -S python-pyvideokit
```

Pacman pulls in system dependencies (FFmpeg, FFprobe, SoX) automatically.

### 🐍 PyPI

```bash
pip install PyVideoKit
```

This installs PyVideoKit-Libs, PyVideoKit-CLI, and PyVideoKit-GUI in one go.
Make sure **FFmpeg**, **FFprobe**, and **SoX** are available in your `PATH`.

## 🚀 Getting started

### ▶️ First run

```bash
pvk-gui        # open the desktop app
pvk --help     # list the command-line tools
```

## 📋 Requirements

- Python 3.10 or newer.
- **FFmpeg**, **FFprobe** and **SoX** in your `PATH`.

## 📚 Learn more

Build the packages from a checkout with `make`:

```bash
make help          # show all available targets
make build-all     # build all wheels (Libs + CLI + GUI + meta-package)
make install-all   # build and install all packages locally
make aur           # build and install AUR packages with makepkg
```

- [Technical guide](TECHNICAL_GUIDE.md): desktop integration for non-Arch
  systems and the build targets.

## ⚖️ License

PyVideoKit is free software released under the **GNU General Public License v3.0** (GPL-3.0). See [LICENSE](LICENSE).
