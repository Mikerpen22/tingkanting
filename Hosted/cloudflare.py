#!/usr/bin/env python3
"""Put the published files on Cloudflare, where phones look first. Usage: python3 cloudflare.py PUBLISHED_DIR

Runs after every refresh, even when nothing changed, so a run that failed is put right by the next one. Files Cloudflare
already has aren't sent again. Cloudflare's own tool would do the same, with a few hundred packages next to our keys.
"""
import base64
import hashlib
import json
import mimetypes
import os
import pathlib
import sys
import urllib.request
import uuid

API = "https://api.cloudflare.com/client/v4/accounts/{account}/workers"
SITE = "/scripts/tingkanting"


def published(folder):
    """Every file and the path it's served at. Leaves out git's own."""
    paths = [path for path in sorted(folder.rglob("*")) if path.is_file()]
    files = {f"/{path.relative_to(folder)}": path.read_bytes() for path in paths if not path.name.startswith(".")}
    if "/data/feed.json" not in files:
        # Whatever isn't sent is taken down.
        raise ValueError(f"no feed in {folder}")
    return files


def fingerprint(path, content):
    """Cloudflare keeps the type with the content, so the ending counts too."""
    return hashlib.sha256(content + pathlib.PurePath(path).suffix.encode()).hexdigest()[:32]


def form(parts):
    """A multipart body from (name, type, content), and its type."""
    line = uuid.uuid4().hex
    body = b"".join(f'--{line}\r\nContent-Disposition: form-data; name="{name}"; filename="{name}"\r\nContent-Type: {kind}\r\n\r\n'.encode()
                    + content + b"\r\n" for name, kind, content in parts)
    return body + f"--{line}--\r\n".encode(), f"multipart/form-data; boundary={line}"


def ask(method, path, body, kind, key):
    headers = {"Authorization": f"Bearer {key}", "Content-Type": kind, "User-Agent": "tingkanting"}
    request = urllib.request.Request(API.format(account=os.environ["CLOUDFLARE_ACCOUNT"]) + path, body, headers, method=method)
    with urllib.request.urlopen(request, timeout=60) as response:
        return json.load(response)["result"]


def main(folder):
    key = os.environ["CLOUDFLARE_KEY"]
    files = published(folder)
    manifest = {path: {"hash": fingerprint(path, content), "size": len(content)} for path, content in files.items()}
    names = {entry["hash"]: path for path, entry in manifest.items()}
    session = ask("POST", f"{SITE}/assets-upload-session", json.dumps({"manifest": manifest}).encode(), "application/json", key)
    done = session["jwt"]
    for bucket in session.get("buckets") or []:
        parts = [(name, mimetypes.guess_type(names[name])[0] or "application/octet-stream", base64.b64encode(files[names[name]])) for name in bucket]
        done = (ask("POST", "/assets/upload?base64=true", *form(parts), session["jwt"]) or {}).get("jwt") or done
    settings = {"compatibility_date": "2026-12-01", "assets": {"jwt": done}}
    ask("PUT", SITE, *form([("metadata", "application/json", json.dumps(settings).encode())]), key)
    print(f"{len(files)} files on Cloudflare, {sum(map(len, session.get('buckets') or []))} of them new")


if __name__ == "__main__":
    main(pathlib.Path(sys.argv[1]))
