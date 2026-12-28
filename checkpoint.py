#!/usr/bin/env python3
"""GERAL: simpan/pulihkan cache ccache antar-run GitHub Actions.

Build Chromium arm64 di runner gratis 4 vCPU butuh +-14 jam, sedangkan
satu job dibatasi 6 jam (run #2 dan #3 cancelled di 6h0m, run #3 baru
36.502/91.271 target = 40%). Script ini menyimpan direktori ccache
sebagai aset Release (tag geral-ccache-a / geral-ccache-b bergantian,
manifest.json diunggah terakhir sebagai tanda checkpoint utuh) supaya
run berikutnya melanjutkan dari cache, bukan dari nol.

Token diambil dari kredensial checkout yang sudah ada di repo
(permissions workflow contents: write). Tanpa token, script hanya
peringatan dan keluar 0 supaya build tetap jalan.
"""
import base64
import hashlib
import json
import os
import subprocess
import sys
import tarfile
import tempfile
import urllib.request

REPO = os.environ.get("GITHUB_REPOSITORY", "Cindyoswald17/android-titanium-browser")
SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
CCACHE_DIR = os.environ.get("CCACHE_DIR", os.path.expanduser("~/.ccache-geral2"))
TAGS = ["geral-ccache2-a", "geral-ccache2-b"] # GERAL clean rebuild 28 Des 2026: namespace baru, checkpoint lama (lintas perubahan argumen) tidak dipulihkan
CHUNK = 1900 * 1024 * 1024  # batas aset Release 2 GiB


def log(msg):
    print("GERAL checkpoint: " + msg, flush=True)


def get_token():
    tok = os.environ.get("GITHUB_TOKEN") or os.environ.get("GH_TOKEN")
    if tok:
        return tok
    try:
        out = subprocess.run(
            ["git", "-C", SCRIPT_DIR, "config", "--get-all",
             "http.https://github.com/.extraheader"],
            capture_output=True, text=True, timeout=30).stdout
    except Exception:
        return None
    for line in out.splitlines():
        # AUTHORIZATION: basic base64(x-access-token:<token>)
        parts = line.strip().split()
        if len(parts) == 3 and parts[1].lower() == "basic":
            try:
                decoded = base64.b64decode(parts[2]).decode()
            except Exception:
                continue
            if ":" in decoded:
                return decoded.split(":", 1)[1]
    return None


TOKEN = get_token()


def api(method, path, data=None, raw_file=None, content_type="application/json"):
    url = "https://api.github.com" + path
    if raw_file:
        url = "https://uploads.github.com" + path
    headers = {
        "Authorization": "Bearer " + TOKEN,
        "Accept": "application/vnd.github+json",
        "X-GitHub-Api-Version": "2022-11-28",
    }
    body = None
    if raw_file:
        headers["Content-Type"] = "application/octet-stream"
        with open(raw_file, "rb") as f:
            body = f.read()
    elif data is not None:
        headers["Content-Type"] = content_type
        body = json.dumps(data).encode()
    req = urllib.request.Request(url, data=body, headers=headers, method=method)
    with urllib.request.urlopen(req, timeout=1800) as resp:
        payload = resp.read()
    return json.loads(payload) if payload else {}


def list_checkpoint_releases():
    releases = api("GET", "/repos/%s/releases?per_page=100" % REPO)
    found = {}
    for rel in releases:
        if rel.get("tag_name") in TAGS:
            found[rel["tag_name"]] = rel
    return found


def manifest_of(rel):
    for asset in rel.get("assets", []):
        if asset["name"] == "manifest.json":
            return asset
    return None


def download(url, dest):
    # curl menangani redirect ke storage; header auth hanya untuk api.github.com
    cmd = ["curl", "-fsSL", "--retry", "3", "-o", dest]
    if "api.github.com" in url:
        cmd += ["-H", "Authorization: Bearer " + TOKEN,
                "-H", "Accept: application/octet-stream"]
    cmd.append(url)
    subprocess.run(cmd, check=True, timeout=1800)


def restore():
    if not TOKEN:
        log("token tidak ditemukan, restore dilewati")
        return 0
    try:
        found = list_checkpoint_releases()
    except Exception as e:
        log("gagal daftar release (%s), restore dilewati" % e)
        return 0
    candidates = [r for r in found.values() if manifest_of(r)]
    if not candidates:
        log("belum ada checkpoint, mulai dari nol")
        return 0
    rel = max(candidates, key=lambda r: r.get("updated_at", ""))
    log("memulihkan checkpoint %s (updated %s)" % (rel["tag_name"], rel.get("updated_at")))
    with tempfile.TemporaryDirectory(dir=os.path.expanduser("~")) as tmp:
        manifest_path = os.path.join(tmp, "manifest.json")
        download(manifest_of(rel)["url"], manifest_path)
        with open(manifest_path) as f:
            manifest = json.load(f)
        assets = {a["name"]: a for a in rel.get("assets", [])}
        tar_path = os.path.join(tmp, "ccache.tar")
        with open(tar_path, "wb") as out:
            for chunk in manifest["chunks"]:
                part = os.path.join(tmp, chunk["name"])
                download(assets[chunk["name"]]["url"], part)
                digest = hashlib.sha256()
                with open(part, "rb") as f:
                    for block in iter(lambda: f.read(1 << 20), b""):
                        digest.update(block)
                        out.write(block)
                if digest.hexdigest() != chunk["sha256"]:
                    log("sha256 %s tidak cocok, restore dibatalkan" % chunk["name"])
                    return 0
        os.makedirs(os.path.dirname(CCACHE_DIR.rstrip("/")), exist_ok=True)
        with tarfile.open(tar_path) as tar:
            tar.extractall(os.path.dirname(CCACHE_DIR.rstrip("/")))
    log("checkpoint terpulihkan ke %s" % CCACHE_DIR)
    return 0


def save():
    if not TOKEN:
        log("token tidak ditemukan, checkpoint tidak disimpan")
        return 0
    if not os.path.isdir(CCACHE_DIR):
        log("direktori ccache tidak ada, tidak ada yang disimpan")
        return 0
    found = list_checkpoint_releases()
    # Tulis ke tag yang BUKAN checkpoint utuh terbaru, supaya checkpoint
    # lama tetap bisa dipakai bila unggahan ini terputus di tengah.
    complete = [r for r in found.values() if manifest_of(r)]
    newest = max(complete, key=lambda r: r.get("updated_at", ""))["tag_name"] if complete else None
    tag = TAGS[1] if newest == TAGS[0] else TAGS[0]
    rel = found.get(tag)
    if rel is None:
        rel = api("POST", "/repos/%s/releases" % REPO, {
            "tag_name": tag,
            "name": "GERAL ccache checkpoint (bukan rilis APK)",
            "body": "Cache compiler antar-run build Geral Browser. Jangan diunduh sebagai APK.",
            "prerelease": True,
        })
    # Hapus aset lama di tag tujuan (manifest dulu = tanda tidak utuh).
    for asset in sorted(rel.get("assets", []),
                        key=lambda a: a["name"] != "manifest.json"):
        api("DELETE", "/repos/%s/releases/assets/%s" % (REPO, asset["id"]))
    with tempfile.TemporaryDirectory(dir=os.path.expanduser("~")) as tmp:
        tar_path = os.path.join(tmp, "ccache.tar")
        with tarfile.open(tar_path, "w") as tar:
            tar.add(CCACHE_DIR, arcname=os.path.basename(CCACHE_DIR.rstrip("/")))
        chunks = []
        with open(tar_path, "rb") as f:
            idx = 0
            while True:
                data = f.read(CHUNK)
                if not data:
                    break
                name = "ccache.tar.part%02d" % idx
                part = os.path.join(tmp, name)
                with open(part, "wb") as pf:
                    pf.write(data)
                chunks.append({"name": name,
                               "sha256": hashlib.sha256(data).hexdigest(),
                               "size": len(data)})
                idx += 1
        log("mengunggah %d chunk checkpoint ke %s" % (len(chunks), tag))
        for chunk in chunks:
            api("POST", "/repos/%s/releases/%s/assets?name=%s"
                % (REPO, rel["id"], chunk["name"]),
                raw_file=os.path.join(tmp, chunk["name"]))
        manifest_path = os.path.join(tmp, "manifest.json")
        with open(manifest_path, "w") as f:
            json.dump({"chunks": chunks,
                       "version": os.environ.get("VERSION", "")}, f)
        api("POST", "/repos/%s/releases/%s/assets?name=manifest.json"
            % (REPO, rel["id"]), raw_file=manifest_path)
    log("checkpoint tersimpan di %s" % tag)
    return 0


if __name__ == "__main__":
    cmd = sys.argv[1] if len(sys.argv) > 1 else ""
    try:
        if cmd == "restore":
            sys.exit(restore())
        elif cmd == "save":
            sys.exit(save())
        else:
            log("perintah tidak dikenal: %r" % cmd)
            sys.exit(2)
    except Exception as e:
        # Checkpoint gagal tidak boleh menggagalkan build itu sendiri;
        # build.sh yang memutuskan dari status compile.
        log("gagal %s: %s" % (cmd, e))
        sys.exit(0)
