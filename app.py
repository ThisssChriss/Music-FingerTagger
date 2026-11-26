# ==============================================================================
# Music Fingertagger — Local Audio Fingerprinting & Metadata Embedding Suite
# Created by Thissschriss | https://github.com/ThisssChriss
# ==============================================================================

import os
import time
import socket
import threading
import webbrowser
from pathlib import Path
from flask import Flask, send_from_directory, request, jsonify
import acoustid
from mutagen.flac import FLAC
from mutagen.id3 import ID3, TXXX, ID3NoHeaderError

APP_NAME = "Music Fingertagger"
APP_VERSION = "1.0.0"
APP_AUTHOR = "Thissschriss"
APP_URL = "https://github.com/ThisssChriss"

BASE_DIR = Path(__file__).resolve().parent
app = Flask(__name__)

# Inject local bin/fpcalc.exe into PATH automatically
LOCAL_BIN = BASE_DIR / "bin"
if LOCAL_BIN.exists():
    os.environ["PATH"] = str(LOCAL_BIN) + os.pathsep + os.environ.get("PATH", "")

DEFAULT_CONFIG = {
    "music_dir": r"D:\music",
    "recursive": True,
    "api_key": "cSpUJKpD",
    "unmatched_dir": r"D:\unmatched",
    "error_dir": r"D:\error",
}

SUPPORTED_EXTS = {".flac", ".mp3", ".m4a", ".ogg", ".wav", ".opus"}

JOB_STATE = {
    "running": False,
    "job_name": "Idle",
    "processed": 0,
    "total": 0,
    "percent": 0.0,
    "current_file": "",
    "cancel_requested": False,
    "results": [],
}


def write_fingerprint_tags(file_path: Path, fingerprint: str, acoustid_id: str, mb_recording_id: str):
    """Embed ACOUSTID_FINGERPRINT, ACOUSTID_ID, and MUSICBRAINZ_TRACKID into FLAC/MP3."""
    ext = file_path.suffix.lower()
    if ext == ".flac":
        audio = FLAC(str(file_path))
        audio["ACOUSTID_FINGERPRINT"] = fingerprint
        if acoustid_id:
            audio["ACOUSTID_ID"] = acoustid_id
        if mb_recording_id:
            audio["MUSICBRAINZ_TRACKID"] = mb_recording_id
        audio.save()
    elif ext == ".mp3":
        try:
            tags = ID3(str(file_path))
        except ID3NoHeaderError:
            tags = ID3()
        tags.add(TXXX(encoding=3, desc="Acoustid Fingerprint", text=fingerprint))
        if acoustid_id:
            tags.add(TXXX(encoding=3, desc="Acoustid Id", text=acoustid_id))
        if mb_recording_id:
            tags.add(TXXX(encoding=3, desc="MusicBrainz Track Id", text=mb_recording_id))
        tags.save(str(file_path), v2_version=3)


@app.route("/")
def index():
    return send_from_directory(str(BASE_DIR / "templates"), "index.html")


@app.route("/api/progress", methods=["GET"])
def api_progress():
    return jsonify(JOB_STATE)


@app.route("/api/cancel", methods=["POST"])
def api_cancel():
    JOB_STATE["cancel_requested"] = True
    return jsonify({"status": "cancelling"})


@app.route("/api/scan", methods=["POST"])
def api_scan():
    if JOB_STATE["running"]:
        return jsonify({"error": "A job is already running"}), 409

    data = request.json or {}
    music_dir = Path(data.get("music_dir", DEFAULT_CONFIG["music_dir"]))
    recursive = bool(data.get("recursive", True))
    api_key = data.get("api_key", DEFAULT_CONFIG["api_key"]).strip()
    auto_write = bool(data.get("auto_write", False))

    if not music_dir.exists():
        return jsonify({"error": f"Directory not found: {music_dir}"}), 400

    iterator = music_dir.rglob("*") if recursive else music_dir.glob("*")
    files = [p for p in iterator if p.is_file() and p.suffix.lower() in SUPPORTED_EXTS]

    def worker():
        JOB_STATE.update({
            "running": True,
            "job_name": "Scanning & Fingerprinting",
            "processed": 0,
            "total": len(files),
            "percent": 0.0,
            "cancel_requested": False,
            "results": [],
        })
        for idx, file_path in enumerate(files, start=1):
            if JOB_STATE["cancel_requested"]:
                break
            JOB_STATE["current_file"] = str(file_path)
            try:
                duration, fingerprint = acoustid.fingerprint_file(str(file_path))
                resp = acoustid.lookup(api_key, fingerprint, duration, meta="recordings compress")
                top_results = resp.get("results", []) if resp.get("status") == "ok" else []
                if top_results:
                    best = top_results[0]
                    acoustid_uuid = best.get("id", "")
                    rec = (best.get("recordings") or [{}])[0]
                    mbid = rec.get("id", "")
                    title = rec.get("title", "")
                    artist = ((rec.get("artists") or [{}])[0]).get("name", "")
                    if auto_write:
                        write_fingerprint_tags(file_path, fingerprint, acoustid_uuid, mbid)
                    JOB_STATE["results"].append({
                        "status": "MATCHED",
                        "score": best.get("score", 0.0),
                        "artist": artist,
                        "title": title,
                        "mbid": mbid,
                        "acoustid": acoustid_uuid,
                        "fingerprint": fingerprint,
                        "fullPath": str(file_path),
                        "tagWritten": auto_write,
                    })
                else:
                    JOB_STATE["results"].append({
                        "status": "UNMATCHED",
                        "score": 0.0,
                        "fullPath": str(file_path),
                        "fingerprint": fingerprint,
                        "tagWritten": False,
                    })
            except Exception as exc:
                JOB_STATE["results"].append({
                    "status": "ERROR",
                    "fullPath": str(file_path),
                    "errorDetail": str(exc),
                })

            JOB_STATE["processed"] = idx
            JOB_STATE["percent"] = round((idx / max(1, len(files))) * 100, 1)
            time.sleep(0.35)

        JOB_STATE["running"] = False

    threading.Thread(target=worker, daemon=True).start()
    return jsonify({"started": True, "total": len(files)})


def find_free_port() -> int:
    with socket.socket(socket.AF_INET, socket.SOCK_STREAM) as s:
        s.bind(("127.0.0.1", 0))
        return s.getsockname()[1]


if __name__ == "__main__":
    port = find_free_port()
    url = f"http://127.0.0.1:{port}"
    print(f"Starting {APP_NAME} v{APP_VERSION} by {APP_AUTHOR} at {url}")
    threading.Timer(1.0, lambda: webbrowser.open(url)).start()
    app.run(host="127.0.0.1", port=port, debug=False, use_reloader=False)
