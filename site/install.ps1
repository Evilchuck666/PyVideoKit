# Install PyVideoKit on Windows with one command, from PowerShell:
#
#   irm https://evilchuck666.github.io/PyVideoKit/install.ps1 | iex
#
# Installs uv (https://docs.astral.sh/uv/) if needed, then the PyVideoKit wheels from PyPI
# on a uv-managed Python 3.13, and adds PyVideoKit shortcuts to the Start menu and the
# desktop. Run it again to update. Works in Windows PowerShell 5.1 and PowerShell 7.
# GNU/Linux and macOS use install.sh instead.
#
# This file must stay ASCII: Windows PowerShell decodes downloaded scripts without
# knowing their encoding.

function Install-PyVideoKit {
    # Errors end this function with a message; 'exit' would close the console that
    # ran 'irm ... | iex'.
    $ErrorActionPreference = 'Stop'
    # The progress bar makes Invoke-WebRequest many times slower in PowerShell 5.1.
    $ProgressPreference = 'SilentlyContinue'
    [Net.ServicePointManager]::SecurityProtocol =
        [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12

    $pythonVersion = '3.13'
    $pypiPackage = 'PyVideoKit'
    $pypiGui = 'PyVideoKit-GUI'
    $pypiCli = 'PyVideoKit-CLI'
    $toolName = 'pyvideokit-gui' # uv names the tool after $pypiGui, normalized
    $dataDir = Join-Path $env:LOCALAPPDATA 'Programs\PyVideoKit'
    $icon = Join-Path $dataDir 'pvk-gui.ico'

    # Native programs write their progress to stderr, which Windows PowerShell 5.1 can
    # turn into errors under 'Stop'. Run them under 'Continue' and check the exit code.
    function Invoke-Native([string]$FilePath, [string[]]$Arguments) {
        $previous = $ErrorActionPreference
        $ErrorActionPreference = 'Continue'
        try {
            & $FilePath @Arguments | Out-Host
        } finally {
            $ErrorActionPreference = $previous
        }
        if ($LASTEXITCODE -ne 0) {
            throw "$(Split-Path -Leaf $FilePath) $($Arguments[0]) failed with exit code $LASTEXITCODE."
        }
    }

    function Get-NativeOutput([string]$FilePath, [string[]]$Arguments) {
        $previous = $ErrorActionPreference
        $ErrorActionPreference = 'Continue'
        try {
            $output = & $FilePath @Arguments 2>$null
        } finally {
            $ErrorActionPreference = $previous
        }
        if ($LASTEXITCODE -ne 0) {
            throw "$(Split-Path -Leaf $FilePath) $($Arguments[0]) failed with exit code $LASTEXITCODE."
        }
        $first = $output | Select-Object -First 1
        if (-not $first) { throw "$(Split-Path -Leaf $FilePath) $($Arguments[0]) printed nothing." }
        return $first.Trim()
    }

    function Find-Uv {
        $command = Get-Command uv -CommandType Application -ErrorAction SilentlyContinue |
            Select-Object -First 1
        if ($command) { return $command.Source }
        $candidates = @(
            $(if ($env:UV_INSTALL_DIR) { Join-Path $env:UV_INSTALL_DIR 'uv.exe' }),
            $(if ($env:XDG_BIN_HOME) { Join-Path $env:XDG_BIN_HOME 'uv.exe' }),
            (Join-Path $env:USERPROFILE '.local\bin\uv.exe'),
            (Join-Path $env:USERPROFILE '.cargo\bin\uv.exe')
        )
        foreach ($candidate in $candidates) {
            if ($candidate -and (Test-Path $candidate)) { return $candidate }
        }
        return $null
    }

    if (-not [Environment]::Is64BitOperatingSystem) {
        throw 'PyVideoKit needs a 64-bit version of Windows: Qt for Python has no 32-bit build.'
    }

    $work = Join-Path ([IO.Path]::GetTempPath()) ('pyvideokit-' + [Guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Path $work | Out-Null
    try {
        # uv installs Python and the packages without administrator rights.
        $uv = Find-Uv
        if (-not $uv) {
            Write-Host "==> Installing uv (https://docs.astral.sh/uv/) to run PyVideoKit on Python $pythonVersion"
            Invoke-Native 'powershell.exe' @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-Command',
                'irm https://astral.sh/uv/install.ps1 | iex')
            $uv = Find-Uv
            if (-not $uv) { throw 'uv was installed, but uv.exe was not found.' }
        }
        # The PyVideoKit meta-package has no commands of its own; uv takes them from the
        # GUI package and, with this option (uv 0.8 and later), from the CLI package.
        $previous = $ErrorActionPreference
        $ErrorActionPreference = 'Continue'
        $help = (& $uv tool install --help 2>$null) -join "`n"
        $ErrorActionPreference = $previous
        if ($help -notmatch '--with-executables-from') {
            Write-Host '==> Updating uv, which is too old for this installer'
            try {
                Invoke-Native $uv @('self', 'update')
            } catch {
                throw 'Update uv (https://docs.astral.sh/uv/getting-started/installation/) and run this again.'
            }
        }

        Write-Host "==> Installing $pypiPackage from PyPI with uv"
        try {
            Invoke-Native $uv @('tool', 'install', '--upgrade', '--python', $pythonVersion,
                '--with', $pypiPackage, '--with-executables-from', $pypiCli, $pypiGui)
        } catch {
            throw "uv could not install PyVideoKit. If PyVideoKit is open, close it and run this again. ($($_.Exception.Message))"
        }

        $toolDir = Join-Path (Get-NativeOutput $uv @('tool', 'dir')) $toolName
        $binDir = Get-NativeOutput $uv @('tool', 'dir', '--bin')
        $python = Join-Path $toolDir 'Scripts\python.exe'
        # pythonw.exe starts the desktop app without a console window; pvk-gui.exe would
        # open one.
        $pythonw = Join-Path $toolDir 'Scripts\pythonw.exe'
        foreach ($path in @($python, $pythonw)) {
            if (-not (Test-Path $path)) { throw "$path is missing after the installation." }
        }
        $version = $null
        try {
            $version = Get-NativeOutput $python @('-I', '-c',
                "from importlib.metadata import version; print(version('$pypiPackage'))")
        } catch {
            Write-Verbose "Could not read the installed version: $_"
        }

        # The clapperboard icon of the AUR package, drawn by the PySide6 that was just
        # installed and saved as a .ico with PNG images, which Windows Vista and later read.
        New-Item -ItemType Directory -Force -Path $dataDir | Out-Null
        $svg = Join-Path $work 'pvk-gui.svg'
        $renderer = Join-Path $work 'render_icon.py'
        Set-Content -Path $svg -Encoding Ascii -Value @'
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 48 48">
  <rect x="4" y="14" width="40" height="30" rx="3" fill="#2d3561"/>
  <rect x="10" y="19" width="28" height="20" rx="2" fill="#1a2038"/>
  <polygon points="18,21 18,37 33,29" fill="#ff6b6b"/>
  <rect x="4" y="6" width="40" height="8" rx="2" fill="#ff6b6b"/>
  <rect x="11" y="6" width="6" height="8" fill="#ffffff"/>
  <rect x="23" y="6" width="6" height="8" fill="#ffffff"/>
  <rect x="35" y="6" width="5" height="8" fill="#ffffff"/>
</svg>
'@
        Set-Content -Path $renderer -Encoding Ascii -Value @'
import struct
import sys

from PySide6.QtCore import QBuffer, QByteArray, QIODevice, Qt
from PySide6.QtGui import QGuiApplication, QImage, QPainter
from PySide6.QtSvg import QSvgRenderer

app = QGuiApplication([sys.argv[0], "-platform", "offscreen"])
renderer = QSvgRenderer(sys.argv[1])
if not renderer.isValid():
    sys.exit("not a valid SVG: " + sys.argv[1])
images = []
for size in (16, 24, 32, 48, 64, 128, 256):
    image = QImage(size, size, QImage.Format.Format_ARGB32)
    image.fill(Qt.GlobalColor.transparent)
    painter = QPainter(image)
    painter.setRenderHint(QPainter.RenderHint.Antialiasing)
    renderer.render(painter)
    painter.end()
    data = QByteArray()
    buffer = QBuffer(data)
    buffer.open(QIODevice.OpenModeFlag.WriteOnly)
    image.save(buffer, "PNG")
    buffer.close()
    images.append((size, bytes(data)))
offset = 6 + 16 * len(images)
with open(sys.argv[2], "wb") as ico:
    ico.write(struct.pack("<HHH", 0, 1, len(images)))
    for size, png in images:
        ico.write(struct.pack("<BBBBHHII", size % 256, size % 256, 0, 0, 1, 32, len(png), offset))
        offset += len(png)
    for size, png in images:
        ico.write(png)
'@
        $iconLocation = "$pythonw,0"
        try {
            Invoke-Native $python @('-I', $renderer, $svg, $icon)
            $iconLocation = "$icon,0"
        } catch {
            Write-Warning "Could not create PyVideoKit's icon; the shortcuts will use Python's."
        }

        $shell = New-Object -ComObject WScript.Shell
        $shortcuts = @(
            (Join-Path ([Environment]::GetFolderPath('Programs')) 'PyVideoKit.lnk'),
            (Join-Path ([Environment]::GetFolderPath('Desktop')) 'PyVideoKit.lnk')
        )
        foreach ($path in $shortcuts) {
            $shortcut = $shell.CreateShortcut($path)
            $shortcut.TargetPath = $pythonw
            $shortcut.Arguments = '-m pyvideokit_gui._main'
            $shortcut.WorkingDirectory = $env:USERPROFILE
            $shortcut.IconLocation = $iconLocation
            $shortcut.Description = 'FFmpeg-based video processing GUI'
            $shortcut.Save()
        }
    } finally {
        Remove-Item -Recurse -Force -Path $work -ErrorAction SilentlyContinue
    }

    # pvk and the other commands live in uv's bin folder: add it to the user's PATH if
    # it is not there yet, and to this session's.
    $userPath = [Environment]::GetEnvironmentVariable('Path', 'User')
    $machinePath = [Environment]::GetEnvironmentVariable('Path', 'Machine')
    if ((("$userPath;$machinePath") -split ';') -notcontains $binDir) {
        Write-Host "==> Adding $binDir to your PATH"
        Invoke-Native $uv @('tool', 'update-shell')
    }
    if (($env:Path -split ';') -notcontains $binDir) { $env:Path = "$binDir;$env:Path" }

    # PyVideoKit runs FFmpeg, FFprobe and SoX; the PyPI packages can't install them.
    $missing = @(@('ffmpeg', 'ffprobe', 'sox') |
        Where-Object { -not (Get-Command $_ -CommandType Application -ErrorAction SilentlyContinue) })
    if ($missing) {
        Write-Warning "Not found in your PATH: $($missing -join ', '). PyVideoKit needs FFmpeg, FFprobe and SoX."
        $packages = @()
        if ($missing -contains 'ffmpeg' -or $missing -contains 'ffprobe') { $packages += 'Gyan.FFmpeg' }
        if ($missing -contains 'sox') { $packages += 'ChrisBagwell.SoX' }
        foreach ($package in $packages) {
            Write-Warning "Install it with: winget install --id $package -e"
        }
        Write-Warning 'Then open a new PowerShell window, so the commands are in PATH.'
    }

    if ($version) { Write-Host "==> Installed PyVideoKit $version." } else { Write-Host '==> Installed PyVideoKit.' }
    Write-Host '==> Open it from the Start menu or the PyVideoKit shortcut on your desktop,'
    Write-Host '    or run: pvk-gui (pvk --help for the commands)'
    Write-Host '==> To uninstall, run this and delete the files below:'
    Write-Host "      $uv tool uninstall $pypiGui"
    Write-Host "      $dataDir"
    foreach ($path in $shortcuts) { Write-Host "      $path" }
}

try {
    Install-PyVideoKit
} catch {
    Write-Host "error: $($_.Exception.Message)" -ForegroundColor Red
}
