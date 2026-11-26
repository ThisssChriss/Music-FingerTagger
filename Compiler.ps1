<#
==============================================================================
  Music Fingertagger - Zero-Intervention End-to-End .EXE & Installer Compiler
  Created by Thissschriss | https://github.com/ThisssChriss
==============================================================================
  Usage (No prompts, completely unattended):
    powershell -NoProfile -ExecutionPolicy Bypass -File .\ftcompile.ps1
#>

$ErrorActionPreference = "Stop"
$ProgressPreference = "SilentlyContinue"

$AppName       = "Music-Fingertagger"
$AppVersion    = "1.0.0"
$Author        = "Thissschriss"
$ProjectRoot   = Split-Path -Parent $MyInvocation.MyCommand.Path
Set-Location $ProjectRoot

Write-Host "======================================================================" -ForegroundColor Cyan
Write-Host "  $AppName v$AppVersion - Automated Standalone .EXE Build Pipeline" -ForegroundColor White
Write-Host "  Created by $Author | https://github.com/ThisssChriss" -ForegroundColor Magenta
Write-Host "======================================================================" -ForegroundColor Cyan
Write-Host ""

# ----------------------------------------------------------------------------
# STEP 1: Verify Python is available (prefer Python 3.11 - 3.13 for PyInstaller)
# ----------------------------------------------------------------------------
Write-Host "[1/6] Checking Python installation..." -ForegroundColor Yellow
$PythonExe = $null

# Check py launcher for stable 3.12 / 3.11 / 3.13 first (avoids 3.15 alpha/beta wheel gaps)
$PyLauncher = Get-Command py -ErrorAction SilentlyContinue
if ($PyLauncher) {
    foreach ($ver in @("-3.12", "-3.11", "-3.13")) {
        try {
            $testPath = & py $ver -c "import sys; print(sys.executable)" 2>$null
            if ($LASTEXITCODE -eq 0 -and $testPath) {
                $PythonExe = $testPath.Trim()
                break
            }
        } catch {}
    }
}

if (-not $PythonExe) {
    $PythonCmd = Get-Command python -ErrorAction SilentlyContinue
    if (-not $PythonCmd) {
        throw "Python was not found in PATH. Install Python 3.11 or 3.12 and re-run."
    }
    $PythonExe = $PythonCmd.Source
}

$PyVer = & $PythonExe --version
Write-Host "      Found: $PyVer ($PythonExe)" -ForegroundColor Green

# ----------------------------------------------------------------------------
# STEP 2: Verify project files exist
# ----------------------------------------------------------------------------
Write-Host "[2/6] Verifying project structure..." -ForegroundColor Yellow
if (-not (Test-Path "$ProjectRoot\app.py")) {
    throw "Missing app.py in $ProjectRoot"
}
if (-not (Test-Path "$ProjectRoot\templates\index.html")) {
    throw "Missing templates\index.html in $ProjectRoot"
}
New-Item -ItemType Directory -Force -Path "$ProjectRoot\bin" | Out-Null
New-Item -ItemType Directory -Force -Path "$ProjectRoot\assets" | Out-Null

# ----------------------------------------------------------------------------
# STEP 3: Auto-download Chromaprint fpcalc.exe if missing
# ----------------------------------------------------------------------------
$FpcalcPath = "$ProjectRoot\bin\fpcalc.exe"
if (-not (Test-Path $FpcalcPath)) {
    Write-Host "[3/6] bin\fpcalc.exe not found - downloading official Chromaprint Windows binary..." -ForegroundColor Yellow
    $ChromaprintUrl = "https://github.com/acoustid/chromaprint/releases/download/v1.5.1/chromaprint-fpcalc-1.5.1-windows-x86_64.zip"
    $TempZip = "$env:TEMP\chromaprint-win64.zip"
    $TempExtract = "$env:TEMP\chromaprint-extract"

    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    Invoke-WebRequest -Uri $ChromaprintUrl -OutFile $TempZip -UseBasicParsing

    if (Test-Path $TempExtract) { Remove-Item $TempExtract -Recurse -Force }
    Expand-Archive -Path $TempZip -DestinationPath $TempExtract -Force

    $ExtractedExe = Get-ChildItem -Path $TempExtract -Filter "fpcalc.exe" -Recurse | Select-Object -First 1
    if (-not $ExtractedExe) {
        throw "Failed to extract fpcalc.exe from Chromaprint archive."
    }

    Copy-Item -Path $ExtractedExe.FullName -Destination $FpcalcPath -Force
    Remove-Item $TempZip -Force -ErrorAction SilentlyContinue
    Remove-Item $TempExtract -Recurse -Force -ErrorAction SilentlyContinue
    Write-Host "      Downloaded and staged bin\fpcalc.exe successfully." -ForegroundColor Green
} else {
    Write-Host "[3/6] Found existing bin\fpcalc.exe." -ForegroundColor Green
}

# ----------------------------------------------------------------------------
# STEP 4: Create isolated virtual environment & install build + runtime packages
# ----------------------------------------------------------------------------
Write-Host "[4/6] Setting up isolated virtual environment and installing dependencies..." -ForegroundColor Yellow
$VenvDir = "$ProjectRoot\venv"
if (-not (Test-Path "$VenvDir\Scripts\python.exe")) {
    & $PythonExe -m venv $VenvDir
}

$VenvPython = "$VenvDir\Scripts\python.exe"

& $VenvPython -m pip install --upgrade pip --quiet
if (Test-Path "$ProjectRoot\requirements.txt") {
    & $VenvPython -m pip install -r "$ProjectRoot\requirements.txt" --quiet
}
# Always ensure build-time compiler & desktop wrapper packages are installed
& $VenvPython -m pip install flask pyacoustid mutagen requests pyinstaller pywebview --quiet
Write-Host "      All Python packages (including PyInstaller) installed cleanly." -ForegroundColor Green

# ----------------------------------------------------------------------------
# STEP 5: Compile standalone single-file .EXE with PyInstaller
# ----------------------------------------------------------------------------
Write-Host "[5/6] Compiling standalone $AppName.exe via PyInstaller..." -ForegroundColor Yellow

# Clean previous build outputs
if (Test-Path "$ProjectRoot\build") { Remove-Item "$ProjectRoot\build" -Recurse -Force }
if (Test-Path "$ProjectRoot\dist")  { Remove-Item "$ProjectRoot\dist" -Recurse -Force }
Get-ChildItem -Path $ProjectRoot -Filter "*.spec" | Remove-Item -Force -ErrorAction SilentlyContinue

$PyInstallerArgs = @(
    "--noconfirm",
    "--clean",
    "--onefile",
    "--windowed",
    "--name", $AppName,
    "--add-data", "templates;templates",
    "--add-data", "assets;assets",
    "--add-binary", "bin\fpcalc.exe;bin",
    "--hidden-import", "clr",
    "--hidden-import", "webview",
    "--hidden-import", "mutagen.flac",
    "--hidden-import", "mutagen.id3",
    "app.py"
)

& $VenvPython -m PyInstaller @PyInstallerArgs

$FinalExe = "$ProjectRoot\dist\$AppName.exe"
if (-not (Test-Path $FinalExe)) {
    throw "PyInstaller build failed: $FinalExe was not generated."
}
$ExeSizeMB = [Math]::Round((Get-Item $FinalExe).Length / 1MB, 2)
Write-Host "      Compiled $FinalExe ($ExeSizeMB MB)" -ForegroundColor Green

# ----------------------------------------------------------------------------
# STEP 6: Optional Silent Windows Setup Installer (Inno Setup 6)
# ----------------------------------------------------------------------------
Write-Host "[6/6] Checking for Inno Setup compiler (installer.iss)..." -ForegroundColor Yellow
$InnoPaths = @(
    "${env:ProgramFiles(x86)}\Inno Setup 6\ISCC.exe",
    "$env:ProgramFiles\Inno Setup 6\ISCC.exe"
)
$IsccExe = $InnoPaths | Where-Object { Test-Path $_ } | Select-Object -First 1

if ($IsccExe -and (Test-Path "$ProjectRoot\installer.iss")) {
    Write-Host "      Inno Setup found - compiling Windows Setup wizard..." -ForegroundColor Cyan
    & $IsccExe /Q "$ProjectRoot\installer.iss"
    $SetupExe = "$ProjectRoot\installer_output\$AppName-Setup-v$AppVersion.exe"
    if (Test-Path $SetupExe) {
        Write-Host "      Created Installer: $SetupExe" -ForegroundColor Green
    }
} else {
    Write-Host "      Inno Setup not installed (skipping optional setup wizard; standalone .exe is ready)." -ForegroundColor DarkGray
}

Write-Host ""
Write-Host "======================================================================" -ForegroundColor Green
Write-Host "  BUILD SUCCEEDED!" -ForegroundColor White
Write-Host "  Standalone App : dist\$AppName.exe" -ForegroundColor Cyan
Write-Host "  Created by     : $Author (https://github.com/ThisssChriss)" -ForegroundColor Magenta
Write-Host "======================================================================" -ForegroundColor Green