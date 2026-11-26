@echo off
title Music Fingertagger - Web UI Launcher (by Thissschriss)
echo ============================================================================
echo   Music Fingertagger v1.0.0 - Web Dashboard Launcher
echo   Created by Thissschriss ^| https://github.com/ThisssChriss
echo ============================================================================
echo.

if not exist "bin\fpcalc.exe" (
    echo [WARNING] bin\fpcalc.exe not found!
    echo Please download Chromaprint from https://acoustid.org/chromaprint
    echo and place fpcalc.exe inside the bin\ folder before scanning.
    echo.
)

if not exist "venv\Scripts\python.exe" (
    echo Creating Python virtual environment...
    python -m venv venv
)

venv\Scripts\python.exe -m pip install --upgrade pip --quiet
venv\Scripts\python.exe -m pip install -r requirements.txt --quiet

echo Launching Music Fingertagger Web UI...
venv\Scripts\python.exe app.py
pause
