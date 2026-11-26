<p align="center">
  <img src="assets/music-fingertagger-logo.svg" alt="Music Fingertagger Logo" width="440" />
</p>

<h1 align="center">Music Fingertagger</h1>

<p align="center">
  <strong>Acoustic Audio Fingerprinting, Instant Tag Embedding &amp; Quarantine Automation Suite</strong><br/>
  Created by <a href="https://github.com/ThisssChriss"><strong>Thissschriss</strong></a> • <a href="https://github.com/ThisssChriss">https://github.com/ThisssChriss</a>
</p>

---

## Overview

**Music Fingertagger** is a lightweight, web-powered audio identification suite built for music collectors, DJs, and self-hosted media server owners (Plex, Jellyfin, Navidrome, Lidarr).

Instead of relying on fragile filenames or incomplete ID3 tags, **Music Fingertagger** analyzes the actual acoustic waveform of every audio file using **Chromaprint (`fpcalc.exe`)**, queries the **AcoustID & MusicBrainz** databases, and writes permanent acoustic identifiers directly into your file metadata—enabling instant, zero-CPU recognition across all future library scans.

---

## Key Features

- **Acoustic Waveform Fingerprinting:** Generates true Chromaprint audio signatures via `bin/fpcalc.exe` for `.flac`, `.mp3`, `.m4a`, `.ogg`, `.wav`, and `.opus` libraries.
- **Permanent Tag Embedding for Instant Future Scans:** Writes `ACOUSTID_ID`, `ACOUSTID_FINGERPRINT`, and `MUSICBRAINZ_TRACKID` directly into FLAC Vorbis Comments and MP3 ID3v2 `TXXX` frames so downstream taggers never have to re-decode audio.
- **Real-Time Job Progress & Control Dashboard:** Live percentage progress bar, processed file counters, dynamic ETA calculations, active file telemetry, and safe mid-batch job cancellation.
- **Automated Quarantine & Folder Isolation:** Moves `UNMATCHED` tracks to `D:\unmatched` and corrupt/unreadable `ERROR` streams to `D:\error` while preserving your original `Artist\Album` subfolder tree.

---

## Project Architecture

```text
Music-Fingertagger/
├── app.py                              # Flask API server & local web dashboard launcher
├── run.bat                             # One-click Windows environment setup & launcher
├── requirements.txt                    # Python dependencies
├── README.md                           # Documentation
├── assets/
│   ├── music-fingertagger-logo.svg     # Official Music Fingertagger vector logo
│   └── thissschriss-badge.svg          # Creator branding badge
├── bin/
│   └── fpcalc.exe                      # Chromaprint binary (place here from acoustid.org)
└── templates/
    └── index.html                      # Interactive Web UI Dashboard
```

---

## Quick Start

1. **Download Chromaprint:** Grab the Windows release from [acoustid.org/chromaprint](https://acoustid.org/chromaprint) and place `fpcalc.exe` inside `bin/fpcalc.exe`.
2. **Install & Launch:** Double-click **`run.bat`**, or run manually in PowerShell:
   ```powershell
   python -m venv venv
   .\venv\Scripts\Activate.ps1
   pip install -r requirements.txt
   python app.py
   ```
3. **Start Scanning:** Your browser will open the dashboard automatically. Enter your music library directory (default: `D:\music`) and your free [AcoustID Application API Key](https://acoustid.org/new-application), then click **1. Run Initial Scan & Online Fingerprint**.

---

## Credits & Author

- **Author:** **Thissschriss**
- **GitHub:** [https://github.com/ThisssChriss](https://github.com/ThisssChriss)
- **Powered By:** AcoustID, MusicBrainz, Chromaprint & Mutagen
