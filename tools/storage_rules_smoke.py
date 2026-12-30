"""Profil fotoğrafı Storage kuralları için emülatör smoke testi (#005b-3).

Çalıştırmak için (Storage Emulator + JDK 21 gerekir):

    firebase emulators:exec --only storage --project demo-neon \
        "python tools/storage_rules_smoke.py"

Bucket: demo-neon.appspot.com (storage.rules /b/{bucket}/o wildcard).
Kullanıcı kimliği Firestore smoke testiyle aynı sahte (unsigned) JWT ile gönderilir.
"""

import json
import sys
import urllib.error
import urllib.parse
import urllib.request

from firestore_rules_smoke import _token

BUCKET = "demo-neon.appspot.com"
BASE = f"http://127.0.0.1:9199/v0/b/{BUCKET}/o"
ALICE_PATH = "profile_photos/alice/avatar.jpg"
JPEG_BYTES = b"\xff\xd8\xff\xe0" + (b"\x00" * 64)
PNG_BYTES = b"\x89PNG\r\n\x1a\n" + (b"\x00" * 64)
TOO_LARGE = JPEG_BYTES + (b"\x00" * (2 * 1024 * 1024))


def _upload(path, data, content_type, uid=None):
    url = f"{BASE}?name={urllib.parse.quote(path, safe='')}"
    headers = {"Content-Type": content_type}
    if uid == "owner":
        headers["Authorization"] = "Bearer owner"
    elif uid:
        headers["Authorization"] = f"Bearer {_token(uid)}"
    req = urllib.request.Request(url, data=data, headers=headers, method="POST")
    try:
        with urllib.request.urlopen(req) as resp:
            raw = resp.read().decode("utf-8")
            return resp.status, (json.loads(raw) if raw else None)
    except urllib.error.HTTPError as exc:
        raw = exc.read().decode("utf-8")
        try:
            return exc.code, json.loads(raw)
        except json.JSONDecodeError:
            return exc.code, raw


def _download(path, uid=None):
    url = f"{BASE}/{urllib.parse.quote(path, safe='')}?alt=media"
    headers = {}
    if uid == "owner":
        headers["Authorization"] = "Bearer owner"
    elif uid:
        headers["Authorization"] = f"Bearer {_token(uid)}"
    req = urllib.request.Request(url, headers=headers, method="GET")
    try:
        with urllib.request.urlopen(req) as resp:
            return resp.status, resp.read()
    except urllib.error.HTTPError as exc:
        return exc.code, b""


def _delete(path, uid=None):
    url = f"{BASE}/{urllib.parse.quote(path, safe='')}"
    headers = {}
    if uid == "owner":
        headers["Authorization"] = "Bearer owner"
    elif uid:
        headers["Authorization"] = f"Bearer {_token(uid)}"
    req = urllib.request.Request(url, headers=headers, method="DELETE")
    try:
        with urllib.request.urlopen(req) as resp:
            return resp.status
    except urllib.error.HTTPError as exc:
        return exc.code


def _check(results, name, status, expected):
    ok = status == expected
    results.append(ok)
    print(f"{'PASS' if ok else 'FAIL'} | {name}: status={status} beklenen={expected}")


def main() -> int:
    results = []

    # Temiz başlangıç (admin bypass).
    _delete(ALICE_PATH, "owner")

    _check(results, "anonim: alice avatar yükle",
           _upload(ALICE_PATH, JPEG_BYTES, "image/jpeg")[0], 403)
    _check(results, "alice: kendi avatarını jpeg yükle",
           _upload(ALICE_PATH, JPEG_BYTES, "image/jpeg", "alice")[0], 200)
    _check(results, "alice: kendi avatarını oku",
           _download(ALICE_PATH, "alice")[0], 200)
    _check(results, "anonim: alice avatarını oku",
           _download(ALICE_PATH)[0], 403)
    _check(results, "bob: alice avatarını oku",
           _download(ALICE_PATH, "bob")[0], 403)
    _check(results, "bob: alice yoluna yükle",
           _upload(ALICE_PATH, JPEG_BYTES, "image/jpeg", "bob")[0], 403)
    _check(results, "bob: alice avatarını sil",
           _delete(ALICE_PATH, "bob"), 403)
    _check(results, "alice: farklı dosya adı (other.jpg) yükle",
           _upload("profile_photos/alice/other.jpg", JPEG_BYTES, "image/jpeg", "alice")[0], 403)
    _check(results, "alice: yanlış contentType (text/plain)",
           _upload(ALICE_PATH, JPEG_BYTES, "text/plain", "alice")[0], 403)
    _check(results, "alice: 2 MB üzeri dosya",
           _upload(ALICE_PATH, TOO_LARGE, "image/jpeg", "alice")[0], 403)
    _check(results, "alice: png ile avatarı güncelle",
           _upload(ALICE_PATH, PNG_BYTES, "image/png", "alice")[0], 200)
    _check(results, "alice: güncellenen avatarı oku",
           _download(ALICE_PATH, "alice")[0], 200)
    _check(results, "alice: kendi avatarını sil",
           _delete(ALICE_PATH, "alice"), 204)
    _check(results, "silindikten sonra avatar yok",
           _download(ALICE_PATH, "alice")[0], 404)

    print(f"SONUÇ: {sum(results)}/{len(results)} geçti")
    return 0 if all(results) else 1


if __name__ == "__main__":
    sys.exit(main())
