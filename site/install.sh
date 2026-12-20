#!/bin/sh
# Install PyVideoKit on GNU/Linux or macOS with one command:
#
#   curl -fsSL https://evilchuck666.github.io/PyVideoKit/install.sh | sh
#   wget -qO- https://evilchuck666.github.io/PyVideoKit/install.sh | sh
#
# What it installs:
#   GNU/Linux, Arch and derivatives  the python-pyvideokit AUR package, with an AUR helper
#                                    (paru, yay, pikaur, trizen) or with makepkg; pacman
#                                    also installs FFmpeg and SoX
#   GNU/Linux, other distributions   the PyVideoKit wheels from PyPI with uv (and a
#                                    uv-managed Python), plus an application menu entry
#   macOS (Intel or Apple Silicon)   the same wheels on a native Python for the Mac's
#                                    processor, plus ~/Applications/PyVideoKit.app
#
# Run it again to update. Windows uses install.ps1 instead.

set -eu

AUR_PACKAGE="python-pyvideokit"
AUR_PACKAGES="python-pyvideokit python-pyvideokit-cli python-pyvideokit-gui python-pyvideokit-libs"
AUR_REPOSITORY="https://aur.archlinux.org/pyvideokit.git"
PYPI_PACKAGE="PyVideoKit"
PYPI_GUI="PyVideoKit-GUI"
PYPI_CLI="PyVideoKit-CLI"
TOOL_NAME="pyvideokit-gui" # uv names the tool after PYPI_GUI, normalized
PYTHON_VERSION="3.13"
UV_INSTALLER="https://astral.sh/uv/install.sh"
MACOS_APP="$HOME/Applications/PyVideoKit.app"

WORKDIR=""

# --------------------------------------------------------------------------------------
# Common helpers
# --------------------------------------------------------------------------------------

say() {
    printf '==> %s\n' "$*"
}

warn() {
    printf 'warning: %s\n' "$*" >&2
}

die() {
    printf 'error: %s\n' "$*" >&2
    exit 1
}

has() {
    command -v "$1" >/dev/null 2>&1
}

# download URL DEST: save a file with curl or wget, whichever the system has.
download() {
    if has curl; then
        curl -fsSL --retry 3 -o "$2" "$1"
    elif has wget; then
        wget -q -O "$2" "$1"
    else
        die "Install curl or wget first."
    fi
}

make_workdir() {
    WORKDIR=$(mktemp -d 2>/dev/null || mktemp -d -t pyvideokit)
    trap 'rm -rf "$WORKDIR"' EXIT
    trap 'exit 130' INT TERM
}

# When this script comes through a pipe, its stdin is the script itself, so commands
# that ask questions read the terminal instead. Without one (CI), they must not ask.
tty_available() {
    # A subshell: a failed redirection must not stop this script.
    (true </dev/tty) 2>/dev/null
}

# run_interactive COMMAND...: run a command that may ask the user something.
run_interactive() {
    if tty_available; then
        "$@" </dev/tty
    else
        "$@"
    fi
}

# confirm_flag: --noconfirm for pacman-style tools when nobody can answer.
confirm_flag() {
    if tty_available; then
        printf ''
    else
        printf '%s' '--noconfirm'
    fi
}

os_release_value() {
    [ -r /etc/os-release ] || return 0
    # shellcheck disable=SC1091
    (. /etc/os-release && eval "printf '%s' \"\${$1:-}\"")
}

# missing_tools: print the FFmpeg and SoX commands that are not in PATH.
missing_tools() {
    for tool in ffmpeg ffprobe sox; do
        has "$tool" || printf '%s ' "$tool"
    done
}

# The clapperboard icon of the AUR package (arch/PKGBUILD), for the menu entry and the app.
write_icon_svg() {
    cat >"$1" <<'EOF'
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 48 48">
  <rect x="4" y="14" width="40" height="30" rx="3" fill="#2d3561"/>
  <rect x="10" y="19" width="28" height="20" rx="2" fill="#1a2038"/>
  <polygon points="18,21 18,37 33,29" fill="#ff6b6b"/>
  <rect x="4" y="6" width="40" height="8" rx="2" fill="#ff6b6b"/>
  <rect x="11" y="6" width="6" height="8" fill="#ffffff"/>
  <rect x="23" y="6" width="6" height="8" fill="#ffffff"/>
  <rect x="35" y="6" width="5" height="8" fill="#ffffff"/>
</svg>
EOF
}

# --------------------------------------------------------------------------------------
# GNU/Linux: Arch Linux and derivatives (AUR package)
# --------------------------------------------------------------------------------------

linux_is_arch_based() {
    for word in $(os_release_value ID) $(os_release_value ID_LIKE); do
        [ "$word" = "arch" ] && return 0
    done
    has pacman && has makepkg
}

arch_find_aur_helper() {
    for helper in paru yay pikaur trizen; do
        if has "$helper"; then
            printf '%s' "$helper"
            return 0
        fi
    done
    return 1
}

arch_install_with_helper() {
    say "Installing $AUR_PACKAGE from the AUR with $1"
    # shellcheck disable=SC2046  # an empty flag must vanish
    run_interactive "$1" -S --needed $(confirm_flag) "$AUR_PACKAGE"
}

# arch_aur_version DIR: pkgver-pkgrel of the AUR package base cloned in DIR.
arch_aur_version() {
    pkgver=$(sed -n 's/^[[:space:]]*pkgver = //p' "$1/.SRCINFO" | head -n 1)
    pkgrel=$(sed -n 's/^[[:space:]]*pkgrel = //p' "$1/.SRCINFO" | head -n 1)
    printf '%s-%s' "$pkgver" "$pkgrel"
}

arch_installed_version() {
    pacman -Q "$AUR_PACKAGE" 2>/dev/null | awk '{ print $2 }'
}

# Without a helper, build the AUR package base: its PKGBUILD makes the meta-package and
# the Libs, CLI and GUI packages, and makepkg -si installs all four.
arch_install_with_makepkg() {
    say "No AUR helper found: building $AUR_PACKAGE with makepkg"
    if ! has makepkg || ! has fakeroot || ! has git; then
        say "Installing base-devel and git (makepkg and the AUR need them)"
        # shellcheck disable=SC2046
        run_interactive sudo pacman -S --needed $(confirm_flag) base-devel git
    fi
    git clone --quiet --depth 1 "$AUR_REPOSITORY" "$WORKDIR/pyvideokit"
    if [ "$(arch_aur_version "$WORKDIR/pyvideokit")" = "$(arch_installed_version)" ]; then
        say "$AUR_PACKAGE $(arch_installed_version) is up to date."
        return 0
    fi
    # makepkg installs the build and runtime dependencies (FFmpeg, SoX, PySide6...)
    # with pacman, builds the wheels from the release tag and installs the packages.
    # shellcheck disable=SC2046
    (cd "$WORKDIR/pyvideokit" && run_interactive makepkg -si --needed $(confirm_flag))
}

arch_install() {
    if [ "$(id -u)" -eq 0 ]; then
        die "Run this as your normal user, not root: it uses sudo when it needs to."
    fi
    if helper=$(arch_find_aur_helper); then
        arch_install_with_helper "$helper"
    else
        arch_install_with_makepkg
    fi
    pacman -Q "$AUR_PACKAGE" >/dev/null 2>&1 || die "$AUR_PACKAGE did not get installed."
    say "Installed $(pacman -Q "$AUR_PACKAGE"), with its application menu entry and icon."
    say "Open PyVideoKit from your application menu, or run: pvk-gui (pvk --help for the commands)"
    say "To uninstall: sudo pacman -Rs $AUR_PACKAGES"
}

# --------------------------------------------------------------------------------------
# GNU/Linux (other distributions) and macOS: PyPI packages with uv
# --------------------------------------------------------------------------------------

UV=""

uv_ensure() {
    if has uv; then
        UV=$(command -v uv)
    elif [ -x "$HOME/.local/bin/uv" ]; then
        UV="$HOME/.local/bin/uv"
    else
        say "Installing uv (https://docs.astral.sh/uv/) to run PyVideoKit on Python $PYTHON_VERSION"
        download "$UV_INSTALLER" "$WORKDIR/uv-install.sh"
        sh "$WORKDIR/uv-install.sh" --quiet </dev/null
        for candidate in "${XDG_BIN_HOME:-}/uv" "$HOME/.local/bin/uv" "$HOME/.cargo/bin/uv"; do
            if [ -x "$candidate" ]; then
                UV="$candidate"
                break
            fi
        done
        [ -n "$UV" ] || die "uv was installed, but its executable was not found."
    fi
    # The PyVideoKit meta-package has no commands of its own; uv takes them from the
    # GUI package and, with this option (uv 0.8 and later), from the CLI package.
    if ! "$UV" tool install --help 2>/dev/null | grep -q -- '--with-executables-from'; then
        say "Updating uv, which is too old for this installer"
        "$UV" self update ||
            die "Update uv (https://docs.astral.sh/uv/getting-started/installation/) and run this again."
    fi
}

# uv_install_pyvideokit PYTHON: install the four PyPI packages in one uv tool, with the
# commands of the GUI (pvk-gui) and the CLI (pvk, trim-video...).
uv_install_pyvideokit() {
    say "Installing $PYPI_PACKAGE from PyPI with uv"
    "$UV" tool install --upgrade --python "$1" \
        --with "$PYPI_PACKAGE" --with-executables-from "$PYPI_CLI" "$PYPI_GUI"
}

uv_bin_dir() {
    "$UV" tool dir --bin
}

uv_tool_python() {
    printf '%s/%s/bin/python' "$("$UV" tool dir)" "$TOOL_NAME"
}

uv_installed_version() {
    "$(uv_tool_python)" -I -c \
        "from importlib.metadata import version; print(version('$PYPI_PACKAGE'))" 2>/dev/null
}

# uv_render_icon SVG SIZE PNG [SIZE PNG]...: draw the icon with the PySide6 that was
# just installed, so no image tool is needed.
uv_render_icon() {
    cat >"$WORKDIR/render_icon.py" <<'EOF'
import sys

from PySide6.QtCore import Qt
from PySide6.QtGui import QGuiApplication, QImage, QPainter
from PySide6.QtSvg import QSvgRenderer

app = QGuiApplication([sys.argv[0], "-platform", "offscreen"])
renderer = QSvgRenderer(sys.argv[1])
if not renderer.isValid():
    sys.exit("not a valid SVG: " + sys.argv[1])
for size, path in zip(sys.argv[2::2], sys.argv[3::2]):
    image = QImage(int(size), int(size), QImage.Format.Format_ARGB32)
    image.fill(Qt.GlobalColor.transparent)
    painter = QPainter(image)
    painter.setRenderHint(QPainter.RenderHint.Antialiasing)
    renderer.render(painter)
    painter.end()
    if not image.save(path):
        sys.exit("could not write " + path)
EOF
    "$(uv_tool_python)" -I "$WORKDIR/render_icon.py" "$@" 2>/dev/null
}

# uv_check_path: the commands live in uv's bin folder; say so if PATH lacks it.
uv_check_path() {
    bin_dir=$(uv_bin_dir)
    case ":$PATH:" in
        *":$bin_dir:"*) ;;
        *) warn "$bin_dir is not in your PATH yet. Open a new terminal, or run: $UV tool update-shell" ;;
    esac
}

# --------------------------------------------------------------------------------------
# GNU/Linux: other distributions (menu entry, system libraries)
# --------------------------------------------------------------------------------------

# Quote a path for the Exec key of a .desktop file.
linux_desktop_quote() {
    printf '"%s"' "$(printf '%s' "$1" | sed 's/[\\"`$]/\\&/g')"
}

# The same entry and icon names as the AUR package, so the two never show up twice.
linux_create_menu_entry() {
    data_home="${XDG_DATA_HOME:-$HOME/.local/share}"
    executable="$(uv_bin_dir)/pvk-gui"
    [ -x "$executable" ] || die "$executable is missing after the installation."

    icon_dir="$data_home/icons/hicolor/scalable/apps"
    mkdir -p "$icon_dir" "$data_home/applications"
    write_icon_svg "$icon_dir/pvk-gui.svg"

    cat >"$data_home/applications/pvk-gui.desktop" <<EOF
[Desktop Entry]
Version=1.0
Type=Application
Name=PyVideoKit
GenericName=Video Processing Tool
Comment=FFmpeg-based video processing GUI
TryExec=$executable
Exec=$(linux_desktop_quote "$executable")
Icon=pvk-gui
Categories=AudioVideo;Video;AudioVideoEditing;
Terminal=false
Keywords=video;ffmpeg;trim;fade;vhs;youtube;convert;
EOF

    if has update-desktop-database; then
        update-desktop-database -q "$data_home/applications" 2>/dev/null || true
    fi
    if has gtk-update-icon-cache && [ -f "$data_home/icons/hicolor/index.theme" ]; then
        gtk-update-icon-cache -q -t "$data_home/icons/hicolor" 2>/dev/null || true
    fi
    say "Added PyVideoKit to your application menu."
}

linux_has_library() {
    for ldconfig in ldconfig /sbin/ldconfig /usr/sbin/ldconfig; do
        if has "$ldconfig"; then
            "$ldconfig" -p 2>/dev/null | grep -q "$1" && return 0
            return 1
        fi
    done
    return 0 # can't tell, so don't warn
}

# PyVideoKit runs FFmpeg, FFprobe and SoX, and Qt's X11 support needs libxcb-cursor;
# the PyPI packages can't install them, so only point them out.
linux_check_dependencies() {
    tools=$(missing_tools)
    missing_xcb=""
    linux_has_library libxcb-cursor.so.0 || missing_xcb=1
    [ -n "$tools$missing_xcb" ] || return 0

    need_ffmpeg=""
    case "$tools" in *ffmpeg* | *ffprobe*) need_ffmpeg=1 ;; esac
    need_sox=""
    case "$tools" in *sox*) need_sox=1 ;; esac

    family=" $(os_release_value ID) $(os_release_value ID_LIKE) "
    case "$family" in
        *" debian "* | *" ubuntu "*)
            command="sudo apt install${need_ffmpeg:+ ffmpeg}${need_sox:+ sox}${missing_xcb:+ libxcb-cursor0}" ;;
        *" fedora "*)
            command="sudo dnf install${need_ffmpeg:+ ffmpeg-free}${need_sox:+ sox}${missing_xcb:+ xcb-util-cursor}" ;;
        *" suse "* | *" opensuse "*)
            command="sudo zypper install${need_ffmpeg:+ ffmpeg}${need_sox:+ sox}${missing_xcb:+ libxcb-cursor0}" ;;
        *)
            command="" ;;
    esac
    [ -z "$tools" ] || warn "Not found in your PATH: ${tools% }. PyVideoKit needs FFmpeg, FFprobe and SoX."
    [ -z "$missing_xcb" ] || warn "libxcb-cursor is missing; Qt needs it to open PyVideoKit on X11."
    if [ -n "$command" ]; then
        warn "Install what is missing with: $command"
    else
        warn "Install what is missing with your distribution's package manager."
    fi
}

linux_install_other() {
    uv_ensure
    uv_install_pyvideokit "$PYTHON_VERSION"
    linux_create_menu_entry
    linux_check_dependencies
    uv_check_path
    data_home="${XDG_DATA_HOME:-$HOME/.local/share}"
    say "Installed PyVideoKit $(uv_installed_version)."
    say "Open PyVideoKit from your application menu, or run: pvk-gui (pvk --help for the commands)"
    say "To uninstall: $UV tool uninstall $PYPI_GUI && rm -f" \
        "$data_home/applications/pvk-gui.desktop" \
        "$data_home/icons/hicolor/scalable/apps/pvk-gui.svg"
}

# --------------------------------------------------------------------------------------
# macOS (Intel or Apple Silicon)
# --------------------------------------------------------------------------------------

# aarch64 or x86_64, as uv names them. hw.optional.arm64 is 1 on Apple Silicon even
# when this shell runs under Rosetta, where uname -m says x86_64.
macos_arch() {
    if [ "$(sysctl -n hw.optional.arm64 2>/dev/null || echo 0)" = "1" ]; then
        printf 'aarch64'
    else
        printf 'x86_64'
    fi
}

# Quote a string for sh, between single quotes.
macos_sh_quote() {
    printf "'%s'" "$(printf '%s' "$1" | sed "s/'/'\\\\''/g")"
}

# macos_create_icon ICNS: render the icon at every size macOS uses and pack it.
macos_create_icon() {
    iconset="$WORKDIR/pvk-gui.iconset"
    mkdir -p "$iconset"
    write_icon_svg "$WORKDIR/pvk-gui.svg"
    uv_render_icon "$WORKDIR/pvk-gui.svg" \
        16 "$iconset/icon_16x16.png" 32 "$iconset/icon_16x16@2x.png" \
        32 "$iconset/icon_32x32.png" 64 "$iconset/icon_32x32@2x.png" \
        128 "$iconset/icon_128x128.png" 256 "$iconset/icon_128x128@2x.png" \
        256 "$iconset/icon_256x256.png" 512 "$iconset/icon_256x256@2x.png" \
        512 "$iconset/icon_512x512.png" 1024 "$iconset/icon_512x512@2x.png" &&
        iconutil -c icns -o "$1" "$iconset"
}

# macos_create_app VERSION: an .app bundle that starts pvk-gui, so PyVideoKit shows up
# in Launchpad, Spotlight and Finder like any other application.
macos_create_app() {
    say "Creating $MACOS_APP"
    executable="$(uv_bin_dir)/pvk-gui"
    [ -x "$executable" ] || die "$executable is missing after the installation."
    rm -rf "$MACOS_APP"
    mkdir -p "$MACOS_APP/Contents/MacOS" "$MACOS_APP/Contents/Resources"

    # Apps opened from Finder get a short PATH without Homebrew or MacPorts, where
    # FFmpeg and SoX usually are; PyVideoKit looks for them in PATH.
    cat >"$MACOS_APP/Contents/MacOS/PyVideoKit" <<EOF
#!/bin/sh
PATH="/opt/homebrew/bin:/usr/local/bin:/opt/local/bin:\$PATH"
export PATH
exec $(macos_sh_quote "$executable") "\$@"
EOF
    chmod 755 "$MACOS_APP/Contents/MacOS/PyVideoKit"

    if ! macos_create_icon "$MACOS_APP/Contents/Resources/pvk-gui.icns"; then
        warn "Could not create PyVideoKit's icon; the app will use a generic one."
    fi

    cat >"$MACOS_APP/Contents/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key>
    <string>PyVideoKit</string>
    <key>CFBundleDisplayName</key>
    <string>PyVideoKit</string>
    <key>CFBundleIdentifier</key>
    <string>io.github.evilchuck666.pyvideokit</string>
    <key>CFBundleExecutable</key>
    <string>PyVideoKit</string>
    <key>CFBundleIconFile</key>
    <string>pvk-gui</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>$1</string>
    <key>CFBundleVersion</key>
    <string>$1</string>
    <key>LSApplicationCategoryType</key>
    <string>public.app-category.video</string>
    <key>NSHighResolutionCapable</key>
    <true/>
</dict>
</plist>
EOF

    lsregister="/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister"
    if [ -x "$lsregister" ]; then
        "$lsregister" -f "$MACOS_APP" 2>/dev/null || true
    fi
}

macos_check_dependencies() {
    tools=$(missing_tools)
    [ -n "$tools" ] || return 0
    warn "Not found in your PATH: ${tools% }. PyVideoKit needs FFmpeg, FFprobe and SoX."
    if has brew; then
        warn "Install them with: brew install ffmpeg sox"
    else
        warn "Install them with Homebrew (https://brew.sh): brew install ffmpeg sox"
    fi
}

macos_install() {
    arch=$(macos_arch)
    if [ "$arch" = "aarch64" ]; then
        say "Apple Silicon Mac: installing PyVideoKit on a native arm64 Python"
    else
        say "Intel Mac: installing PyVideoKit on an x86_64 Python"
    fi
    uv_ensure
    # Naming the architecture keeps Python and PySide6 native even when this shell
    # runs under Rosetta.
    uv_install_pyvideokit "cpython-$PYTHON_VERSION-macos-$arch"
    version=$(uv_installed_version) || version=""
    macos_create_app "${version:-0}"
    macos_check_dependencies
    uv_check_path
    say "Installed PyVideoKit $version."
    say "Open it from Launchpad, Spotlight or $MACOS_APP, or run: pvk-gui (pvk --help for the commands)"
    say "To uninstall: $UV tool uninstall $PYPI_GUI && rm -rf \"$MACOS_APP\""
}

# --------------------------------------------------------------------------------------
# Entry point
# --------------------------------------------------------------------------------------

main() {
    make_workdir
    case "$(uname -s)" in
        Linux)
            if linux_is_arch_based; then
                arch_install
            else
                linux_install_other
            fi
            ;;
        Darwin)
            macos_install
            ;;
        *)
            die "This script supports GNU/Linux and macOS. On Windows, run in PowerShell:" \
                "irm https://evilchuck666.github.io/PyVideoKit/install.ps1 | iex"
            ;;
    esac
}

main "$@"
