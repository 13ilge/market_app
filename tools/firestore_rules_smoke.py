"""Firestore Faz-1 güvenlik kuralları için emülatör smoke testi (#005a).

Çalıştırmak için (Firestore Emulator + JDK 21 gerekir):

    firebase emulators:exec --only firestore --project demo-neon \
        "python tools/firestore_rules_smoke.py"

Kurallar emülatörde `firestore.rules` dosyasından yüklenir; istekler REST API
üzerinden sahte (unsigned) JWT'lerle gönderilir. Emülatörde `Authorization:
Bearer owner` yönetici erişimi sağlar.
"""

import base64
import json
import sys
import urllib.error
import urllib.request

PROJECT = "demo-neon"
BASE = f"http://127.0.0.1:8181/v1/projects/{PROJECT}/databases/(default)/documents"


def _b64url(data: bytes) -> str:
    return base64.urlsafe_b64encode(data).rstrip(b"=").decode()


def _token(uid: str) -> str:
    header = _b64url(json.dumps({"alg": "none", "typ": "JWT"}).encode())
    payload = _b64url(json.dumps({
        "sub": uid,
        "user_id": uid,
        "aud": PROJECT,
        "iss": f"https://securetoken.google.com/{PROJECT}",
        "iat": 1700000000,
        "exp": 4000000000,
        "firebase": {"sign_in_provider": "password"},
    }).encode())
    return f"{header}.{payload}."


def _request(method, path, body=None, uid=None):
    headers = {"Content-Type": "application/json"}
    if uid == "owner":
        headers["Authorization"] = "Bearer owner"
    elif uid:
        headers["Authorization"] = f"Bearer {_token(uid)}"
    data = json.dumps(body).encode() if body is not None else None
    req = urllib.request.Request(BASE + path, data=data, headers=headers, method=method)
    try:
        with urllib.request.urlopen(req) as resp:
            return resp.status
    except urllib.error.HTTPError as exc:
        return exc.code


def _check(results, name, method, path, body=None, uid=None, expected=200):
    status = _request(method, path, body, uid)
    ok = status == expected
    results.append(ok)
    print(f"{'PASS' if ok else 'FAIL'} | {name}: status={status} beklenen={expected}")


def main() -> int:
    results = []
    user_alice = {"fields": {
        "email": {"stringValue": "alice@example.com"},
        "full_name": {"stringValue": "Alice"},
    }}
    community = {"fields": {
        "name": {"stringValue": "Ev"},
        "join_code": {"stringValue": "123456"},
        "created_by": {"stringValue": "alice"},
    }}
    member_admin = {"fields": {
        "user_id": {"stringValue": "alice"},
        "community_id": {"stringValue": "c1"},
        "role": {"stringValue": "admin"},
    }}
    member_admin_bob = {"fields": {
        "user_id": {"stringValue": "bob"},
        "community_id": {"stringValue": "c1"},
        "role": {"stringValue": "admin"},
    }}
    member_member_bob = {"fields": {
        "user_id": {"stringValue": "bob"},
        "community_id": {"stringValue": "c1"},
        "role": {"stringValue": "member"},
    }}
    item = {"fields": {
        "title": {"stringValue": "Süt"},
        "category": {"stringValue": "Market"},
        "communityId": {"stringValue": "c1"},
        "isDone": {"booleanValue": False},
    }}
    item_moved = {"fields": {
        "title": {"stringValue": "Süt"},
        "category": {"stringValue": "Market"},
        "communityId": {"stringValue": "baska"},
        "isDone": {"booleanValue": True},
    }}
    market = {"fields": {
        "name": {"stringValue": "A101"},
        "lat": {"doubleValue": 38.3},
        "lng": {"doubleValue": 38.2},
    }}
    log_alice = {"fields": {
        "user_id": {"stringValue": "alice"},
        "community_id": {"stringValue": "c1"},
        "action": {"stringValue": "add"},
        "item_title": {"stringValue": "Süt"},
    }}

    # Katalog: admin bypass ile hazırlanır; anonim kapalı, oturumlu salt okunur.
    _check(results, "admin: markets/m1 oluştur", "PATCH", "/markets/m1", market, "owner")
    _check(results, "anonim: markets/m1 oku", "GET", "/markets/m1", None, None, 403)
    _check(results, "alice: markets/m1 oku", "GET", "/markets/m1", None, "alice")
    _check(results, "alice: markets/m1 yaz", "PATCH", "/markets/m1", market, "alice", 403)

    # users
    _check(results, "alice: kendi users dokümanını oluştur", "PATCH", "/users/alice", user_alice, "alice")
    _check(results, "anonim: users/alice get", "GET", "/users/alice", None, None, 403)
    _check(results, "bob: users/alice get", "GET", "/users/alice", None, "bob", 403)
    _check(results, "alice: users list", "GET", "/users", None, "alice", 403)
    # profile_screen user.displayName null yazabildiği için null alanlar kabul edilmeli.
    _check(results, "alice: profil fotoğrafı (name null + photo_64)", "PATCH", "/users/alice", {
        "fields": {
            "email": {"stringValue": "alice@example.com"},
            "name": {"nullValue": None},
            "photo_64": {"stringValue": "QUJDRA=="},
        },
    }, "alice")

    # communities & community_members
    _check(results, "alice: communities/c1 oluştur", "PATCH", "/communities/c1", community, "alice")
    _check(results, "alice: kendini admin ekle", "PATCH", "/community_members/m1", member_admin, "alice")
    _check(results, "bob: başkasının grubuna admin ekle", "PATCH", "/community_members/m2", member_admin_bob, "bob", 403)
    _check(results, "bob: gruba member olarak katıl", "PATCH", "/community_members/m3", member_member_bob, "bob")
    _check(results, "alice: community_members list", "GET", "/community_members", None, "alice")

    # items
    _check(results, "alice: items/i1 oluştur", "PATCH", "/items/i1", item, "alice")
    _check(results, "bob: items/i1 communityId değiştir", "PATCH", "/items/i1", item_moved, "bob", 403)
    _check(results, "alice: items/i1 isDone güncelle", "PATCH", "/items/i1", {"fields": {
        "title": {"stringValue": "Süt"},
        "category": {"stringValue": "Market"},
        "communityId": {"stringValue": "c1"},
        "isDone": {"booleanValue": True},
    }}, "alice")

    # activity_logs
    _check(results, "alice: activity_logs/log1 oluştur", "PATCH", "/activity_logs/log1", log_alice, "alice")
    spoof = {"fields": {
        "user_id": {"stringValue": "alice"},
        "community_id": {"stringValue": "c1"},
        "action": {"stringValue": "add"},
        "item_title": {"stringValue": "Süt"},
    }}
    _check(results, "bob: alice adına sahte log", "PATCH", "/activity_logs/log2", spoof, "bob", 403)
    _check(results, "alice: log1 sil (denetim kapalı)", "DELETE", "/activity_logs/log1", None, "alice", 403)

    # kullanılmayan koleksiyonlar
    _check(results, "alice: feedbacks yaz", "PATCH", "/feedbacks/f1", {"fields": {"message": {"stringValue": "x"}}}, "alice", 403)

    print(f"SONUÇ: {sum(results)}/{len(results)} geçti")
    return 0 if all(results) else 1


if __name__ == "__main__":
    sys.exit(main())
