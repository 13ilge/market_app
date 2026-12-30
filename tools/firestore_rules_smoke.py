"""Faz-2 Firestore güvenlik kuralları için emülatör smoke testi (#005b-2).

Çalıştırmak için (Firestore Emulator + JDK 21 gerekir):

    firebase emulators:exec --only firestore --project demo-neon \
        "python tools/firestore_rules_smoke.py"

Kurallar emülatörde `firestore.rules` dosyasından yüklenir. İstekler REST API
üzerinden sahte (unsigned) JWT'lerle gönderilir. `Authorization: Bearer owner`
emülatörde yönetici (kuralları bypass eden) erişim sağlar.
"""

import base64
import json
import sys
import urllib.error
import urllib.parse
import urllib.request

PROJECT = "demo-neon"
DOC_ROOT = f"projects/{PROJECT}/databases/(default)/documents"
BASE = f"http://127.0.0.1:8181/v1/{DOC_ROOT}"
RUN_QUERY_URL = BASE + ":runQuery"
COMMIT_URL = BASE + ":commit"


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


def _request(method, url, body=None, uid=None):
    headers = {"Content-Type": "application/json"}
    if uid == "owner":
        headers["Authorization"] = "Bearer owner"
    elif uid:
        headers["Authorization"] = f"Bearer {_token(uid)}"
    data = json.dumps(body).encode() if body is not None else None
    req = urllib.request.Request(url, data=data, headers=headers, method=method)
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


def _path(path: str) -> str:
    return f"{BASE}/{path.lstrip('/')}"


def _doc_name(path: str) -> str:
    return f"{DOC_ROOT}/{path.lstrip('/')}"


def _check(results, name, method, path, body=None, uid=None, expected=200):
    status, _ = _request(method, _path(path), body, uid)
    ok = status == expected
    results.append(ok)
    print(f"{'PASS' if ok else 'FAIL'} | {name}: status={status} beklenen={expected}")


def _commit(uid, writes):
    return _request("POST", COMMIT_URL, {"writes": writes}, uid)


def _write_doc(path, fields, exists=False, current_document_exists=None):
    write = {"update": {"name": _doc_name(path), "fields": fields}}
    if current_document_exists is not None:
        write["currentDocument"] = {"exists": current_document_exists}
    elif exists:
        write["currentDocument"] = {"exists": True}
    return write


def _field_filter(field, op, value):
    return {
        "fieldFilter": {
            "field": {"fieldPath": field},
            "op": op,
            "value": value,
        }
    }


def _check_query(results, name, uid, collection_id, filters, expected,
                 order_by=None, limit=20, min_results=None):
    sq = {"from": [{"collectionId": collection_id}], "limit": limit}
    if len(filters) == 1:
        sq["where"] = filters[0]
    elif filters:
        sq["where"] = {"compositeFilter": {"op": "AND", "filters": filters}}
    if order_by:
        sq["orderBy"] = [{
            "field": {"fieldPath": order_by[0]},
            "direction": order_by[1],
        }]
    status, body = _request("POST", RUN_QUERY_URL, {"structuredQuery": sq}, uid)
    count = None
    if status == 200 and isinstance(body, list):
        count = sum(1 for item in body if "document" in item)
    ok = status == expected
    if ok and expected == 200 and min_results is not None:
        ok = count is not None and count >= min_results
    results.append(ok)
    suffix = f", sonuç={count}" if count is not None else ""
    print(f"{'PASS' if ok else 'FAIL'} | {name}: status={status} beklenen={expected}{suffix}")


def _community_fields(name, code, created_by):
    return {
        "name": {"stringValue": name},
        "join_code": {"stringValue": code},
        "created_by": {"stringValue": created_by},
    }


def _join_code_fields(community_id, name, created_by):
    return {
        "community_id": {"stringValue": community_id},
        "community_name": {"stringValue": name},
        "created_by": {"stringValue": created_by},
    }


def _member_fields(uid, community_id, community_name, role, join_code=None):
    fields = {
        "user_id": {"stringValue": uid},
        "email": {"stringValue": f"{uid}@example.com"},
        "full_name": {"stringValue": uid.capitalize()},
        "community_id": {"stringValue": community_id},
        "community_name": {"stringValue": community_name},
        "role": {"stringValue": role},
    }
    if join_code is not None:
        fields["join_code"] = {"stringValue": join_code}
    return fields


def _item_fields(item_id, community_id, title="Süt", is_done=False):
    return {
        "title": {"stringValue": title},
        "category": {"stringValue": "Market"},
        "communityId": {"stringValue": community_id},
        "isDone": {"booleanValue": is_done},
        "addedBy": {"stringValue": "test"},
    }


def _log_fields(uid, community_id, item_title="Süt", timestamp="2026-12-30T10:00:00Z"):
    return {
        "user_id": {"stringValue": uid},
        "user_name": {"stringValue": uid.capitalize()},
        "community_id": {"stringValue": community_id},
        "action": {"stringValue": "add"},
        "item_title": {"stringValue": item_title},
        "timestamp": {"timestampValue": timestamp},
    }


def main() -> int:
    results = []

    # ---------------------------------------------------------------
    # Yönetici (kuralları bypass eden) hazırlık verisi
    # ---------------------------------------------------------------
    setup = [
        ("users/alice", {
            "email": {"stringValue": "alice@example.com"},
            "full_name": {"stringValue": "Alice"},
            # Legacy Base64 alanı: yeni yazım kapalı, mevcut belge temizlenebilmeli.
            "photo_64": {"stringValue": "LEGACY"},
        }),
        ("users/bob", {
            "email": {"stringValue": "bob@example.com"},
            "full_name": {"stringValue": "Bob"},
        }),
        ("users/carol", {
            "email": {"stringValue": "carol@example.com"},
            "full_name": {"stringValue": "Carol"},
        }),
        ("markets/m1", {
            "name": {"stringValue": "A101"},
            "lat": {"doubleValue": 38.3},
            "lng": {"doubleValue": 38.2},
        }),
        ("communities/c1", _community_fields("Ev", "123456", "alice")),
        ("join_codes/123456", _join_code_fields("c1", "Ev", "alice")),
        ("community_members/c1_alice", _member_fields("alice", "c1", "Ev", "admin")),
        ("communities/h1", _community_fields("Yabancı", "300001", "dave")),
        ("join_codes/300001", _join_code_fields("h1", "Yabancı", "dave")),
        ("community_members/h1_dave", _member_fields("dave", "h1", "Yabancı", "admin")),
        ("items/h1_item", _item_fields("h1_item", "h1", "Yabancı ürün")),
        ("activity_logs/h1_log", _log_fields("dave", "h1")),
    ]

    codes = {}
    for index in range(1, 10):
        cid = f"g{index}"
        code = str(200000 + index)
        codes[cid] = code
        setup.append((f"communities/{cid}", _community_fields(f"Grup {index}", code, "alice")))
        setup.append((f"join_codes/{code}", _join_code_fields(cid, f"Grup {index}", "alice")))
        setup.append((f"community_members/{cid}_alice",
                      _member_fields("alice", cid, f"Grup {index}", "member")))

    setup.extend([
        ("items/g1_item", _item_fields("g1_item", "g1", "Ekmek")),
        ("items/g2_item", _item_fields("g2_item", "g2", "Peynir")),
        ("items/personal_alice", _item_fields("personal_alice", "alice", "Kişisel")),
        ("activity_logs/g1_log", _log_fields("alice", "g1", timestamp="2026-12-30T10:00:00Z")),
        ("activity_logs/g2_log", _log_fields("alice", "g2", timestamp="2026-12-30T10:05:00Z")),
    ])

    for path, fields in setup:
        status, body = _request("PATCH", _path(path), {"fields": fields}, "owner")
        if status != 200:
            print(f"HATA | hazırlık yazılamadı: {path} status={status} {body}")
            return 1

    # ---------------------------------------------------------------
    # Katalog & kullanıcı kuralları (Faz-1'den korunanlar)
    # ---------------------------------------------------------------
    _check(results, "anonim: markets/m1 oku", "GET", "markets/m1", None, None, 403)
    _check(results, "alice: markets/m1 oku", "GET", "markets/m1", None, "alice", 200)
    _check(results, "alice: markets/m1 yaz", "PATCH", "markets/m1",
           {"fields": {"name": {"stringValue": "X"}}}, "alice", 403)
    _check(results, "alice: feedbacks yaz", "PATCH", "feedbacks/f1",
           {"fields": {"message": {"stringValue": "x"}}}, "alice", 403)

    _check(results, "alice: users/alice oku", "GET", "users/alice", None, "alice", 200)
    _check(results, "bob: users/alice oku", "GET", "users/alice", None, "bob", 403)
    _check(results, "alice: users list", "GET", "users", None, "alice", 403)
    _check(results, "alice: legacy photo_64 dururken name(null)+email güncelle", "PATCH",
           "users/alice?updateMask.fieldPaths=name&updateMask.fieldPaths=email", {
               "fields": {
                   "email": {"stringValue": "alice@example.com"},
                   "name": {"nullValue": None},
               },
           }, "alice", 200)
    _check(results, "alice: yeni photo_64 yazımı reddedilir", "PATCH",
           "users/alice?updateMask.fieldPaths=photo_64", {
               "fields": {"photo_64": {"stringValue": "QUJDRA=="}},
           }, "alice", 403)
    _check(results, "alice: photoUrl kaydet + photo_64 temizle", "PATCH", "users/alice", {
        "fields": {
            "email": {"stringValue": "alice@example.com"},
            "full_name": {"stringValue": "Alice"},
            "name": {"nullValue": None},
            "photoUrl": {"stringValue": "http://example.com/avatar.jpg"},
        },
    }, "alice", 200)
    _check(results, "alice: data: URL photoUrl reddedilir", "PATCH",
           "users/alice?updateMask.fieldPaths=photoUrl", {
               "fields": {
                   "photoUrl": {"stringValue": "data:image/png;base64,QUJDRA=="},
               },
           }, "alice", 403)
    _check(results, "newbie: photo_64 ile create reddedilir", "PATCH", "users/newbie", {
        "fields": {
            "email": {"stringValue": "newbie@example.com"},
            "photo_64": {"stringValue": "QUJDRA=="},
        },
    }, "newbie", 403)
    _check(results, "newbie: photoUrl ile create kabul edilir", "PATCH", "users/newbie", {
        "fields": {
            "email": {"stringValue": "newbie@example.com"},
            "photoUrl": {"stringValue": "http://example.com/newbie.jpg"},
        },
    }, "newbie", 200)

    # ---------------------------------------------------------------
    # join_codes & communities
    # ---------------------------------------------------------------
    _check(results, "alice: join_codes/123456 get", "GET", "join_codes/123456", None, "alice", 200)
    _check(results, "carol: join_codes/123456 get (oturumlu)", "GET", "join_codes/123456", None, "carol", 200)
    _check(results, "carol: join_codes list", "GET", "join_codes", None, "carol", 403)
    _check(results, "alice: join_codes/123456 güncelle", "PATCH", "join_codes/123456",
           {"fields": _join_code_fields("c1", "Ev", "alice")}, "alice", 403)
    _check(results, "bob: başkasının topluluğu için join_codes oluştur", "PATCH", "join_codes/777777",
           {"fields": _join_code_fields("c1", "Ev", "bob")}, "bob", 403)

    _check(results, "alice (kurucu): communities/c1 get", "GET", "communities/c1", None, "alice", 200)
    _check(results, "bob (üye değil): communities/c1 get", "GET", "communities/c1", None, "bob", 403)
    _check(results, "alice: communities list", "GET", "communities", None, "alice", 403)

    # ---------------------------------------------------------------
    # community_members: deterministik ID + join_code + admin escalation
    # ---------------------------------------------------------------
    _check(results, "bob: yanlış memberId (m2) ile katıl", "PATCH", "community_members/m2",
           {"fields": _member_fields("bob", "c1", "Ev", "member", "123456")}, "bob", 403)
    _check(results, "bob: yanlış join_code ile katıl", "PATCH", "community_members/c1_bob",
           {"fields": _member_fields("bob", "c1", "Ev", "member", "000000")}, "bob", 403)
    _check(results, "bob: kendini admin ekle", "PATCH", "community_members/c1_bob",
           {"fields": _member_fields("bob", "c1", "Ev", "admin", "123456")}, "bob", 403)
    _check(results, "bob: doğru join_code ile katıl", "PATCH", "community_members/c1_bob",
           {"fields": _member_fields("bob", "c1", "Ev", "member", "123456")}, "bob", 200)
    _check(results, "bob (üye): communities/c1 get", "GET", "communities/c1", None, "bob", 200)
    _check(results, "bob (üye): community_members/c1_alice get", "GET", "community_members/c1_alice", None, "bob", 200)
    _check(results, "carol (üye değil): community_members/c1_alice get", "GET", "community_members/c1_alice", None, "carol", 403)
    _check(results, "alice: üyeliği güncelle (update false)", "PATCH", "community_members/c1_alice",
           {"fields": _member_fields("alice", "c1", "Ev", "member")}, "alice", 403)

    # ---------------------------------------------------------------
    # Sorgu testleri (:runQuery) — QAP / exists() davranışı
    # ---------------------------------------------------------------
    for collection in ["communities", "community_members", "items", "activity_logs", "join_codes"]:
        _check(results, f"alice: filtresiz {collection} list", "GET", collection, None, "alice", 403)

    _check_query(results, "bob: kendi üyelikleri (user_id == bob)", "bob", "community_members",
                 [_field_filter("user_id", "EQUAL", {"stringValue": "bob"})], 200, min_results=1)
    _check_query(results, "bob (üye): c1 üyeleri (community_id == c1)", "bob", "community_members",
                 [_field_filter("community_id", "EQUAL", {"stringValue": "c1"})], 200, min_results=2)
    _check_query(results, "carol (üye değil): c1 üyeleri", "carol", "community_members",
                 [_field_filter("community_id", "EQUAL", {"stringValue": "c1"})], 403)
    _check_query(results, "alice (üye): g1 items", "alice", "items",
                 [_field_filter("communityId", "EQUAL", {"stringValue": "g1"})], 200, min_results=1)
    _check_query(results, "carol (üye değil): g1 items", "carol", "items",
                 [_field_filter("communityId", "EQUAL", {"stringValue": "g1"})], 403)
    _check_query(results, "alice: kişisel items (communityId == alice)", "alice", "items",
                 [_field_filter("communityId", "EQUAL", {"stringValue": "alice"})], 200, min_results=1)
    _check_query(results, "bob: alice kişisel items", "bob", "items",
                 [_field_filter("communityId", "EQUAL", {"stringValue": "alice"})], 403)
    _check_query(results, "alice: items IN 9 grup + kişisel (10 değer)", "alice", "items",
                 [_field_filter("communityId", "IN", {"arrayValue": {"values": [
                     {"stringValue": f"g{i}"} for i in range(1, 10)
                 ] + [{"stringValue": "alice"}]}})],
                 200, min_results=2)
    _check_query(results, "bob: items IN alice'in 9 grubu + kişisel", "bob", "items",
                 [_field_filter("communityId", "IN", {"arrayValue": {"values": [
                     {"stringValue": f"g{i}"} for i in range(1, 10)
                 ] + [{"stringValue": "alice"}]}})],
                 403)
    _check_query(results, "alice: activity_logs IN c1+g1..g9 (10 grup)", "alice", "activity_logs",
                 [_field_filter("community_id", "IN", {"arrayValue": {"values": [
                     {"stringValue": "c1"}
                 ] + [{"stringValue": f"g{i}"} for i in range(1, 10)]}})],
                 200, order_by=("timestamp", "DESCENDING"), limit=1, min_results=1)
    _check_query(results, "alice: activity_logs IN üye olmadığı h1 dahil", "alice", "activity_logs",
                 [_field_filter("community_id", "IN", {"arrayValue": {"values": [
                     {"stringValue": "g1"}, {"stringValue": "h1"}
                 ]}})],
                 403)
    _check_query(results, "dave (üye değil): activity_logs g1", "dave", "activity_logs",
                 [_field_filter("community_id", "EQUAL", {"stringValue": "g1"})], 403)

    # ---------------------------------------------------------------
    # items & activity_logs doğrudan erişim / yazma
    # ---------------------------------------------------------------
    _check(results, "alice (üye): items/g1_item get", "GET", "items/g1_item", None, "alice", 200)
    _check(results, "carol (üye değil): items/g1_item get", "GET", "items/g1_item", None, "carol", 403)
    _check(results, "alice: items/personal_alice get", "GET", "items/personal_alice", None, "alice", 200)
    _check(results, "bob: items/personal_alice get", "GET", "items/personal_alice", None, "bob", 403)
    _check(results, "alice: items/g1_item isDone güncelle", "PATCH", "items/g1_item",
           {"fields": _item_fields("g1_item", "g1", "Ekmek", True)}, "alice", 200)
    _check(results, "alice: items/g1_item communityId taşı", "PATCH", "items/g1_item",
           {"fields": _item_fields("g1_item", "g2", "Ekmek", True)}, "alice", 403)
    _check(results, "bob (c1 üyesi): c1'e item ekle", "PATCH", "items/c1_bob_item",
           {"fields": _item_fields("c1_bob_item", "c1", "Yoğurt")}, "bob", 200)
    _check(results, "bob: üyesi olmadığı h1'e item ekle", "PATCH", "items/h1_bob_item",
           {"fields": _item_fields("h1_bob_item", "h1", "Yoğurt")}, "bob", 403)
    _check(results, "bob: g1 item sil (üye değil)", "DELETE", "items/g1_item", None, "bob", 403)
    _check(results, "bob: c1'e log ekle", "PATCH", "activity_logs/c1_bob_log",
           {"fields": _log_fields("bob", "c1")}, "bob", 200)
    _check(results, "bob: g1'e log ekle (üye değil)", "PATCH", "activity_logs/g1_bob_log",
           {"fields": _log_fields("bob", "g1")}, "bob", 403)
    _check(results, "bob: alice adına sahte log", "PATCH", "activity_logs/c1_spoof_log",
           {"fields": _log_fields("alice", "c1")}, "bob", 403)
    _check(results, "alice: activity_logs/g1_log sil", "DELETE", "activity_logs/g1_log", None, "alice", 403)

    # ---------------------------------------------------------------
    # Atomik batch createCommunityWithAdmin + join_code çakışması
    # ---------------------------------------------------------------
    c9_writes = [
        _write_doc("communities/c9", _community_fields("Atomik", "654321", "alice"),
                   current_document_exists=False),
        _write_doc("join_codes/654321", _join_code_fields("c9", "Atomik", "alice"),
                   current_document_exists=False),
        _write_doc("community_members/c9_alice", _member_fields("alice", "c9", "Atomik", "admin"),
                   current_document_exists=False),
    ]
    status, body = _commit("alice", c9_writes)
    ok = status == 200
    results.append(ok)
    print(f"{'PASS' if ok else 'FAIL'} | alice: atomik batch createCommunityWithAdmin: status={status} beklenen=200")

    _check(results, "alice: yeni topluluk c9 get", "GET", "communities/c9", None, "alice", 200)
    _check(results, "carol: join_codes/654321 get", "GET", "join_codes/654321", None, "carol", 200)

    collision_writes = [
        _write_doc("communities/c10", _community_fields("Çakışma", "654321", "alice"),
                   current_document_exists=False),
        _write_doc("join_codes/654321", _join_code_fields("c10", "Çakışma", "alice"),
                   current_document_exists=False),
        _write_doc("community_members/c10_alice", _member_fields("alice", "c10", "Çakışma", "admin"),
                   current_document_exists=False),
    ]
    status, _ = _commit("alice", collision_writes)
    ok = status in (403, 409)
    results.append(ok)
    print(f"{'PASS' if ok else 'FAIL'} | alice: join_code çakışan batch reddedilir: status={status} beklenen=403/409")
    status, _ = _request("GET", _path("communities/c10"), None, "owner")
    ok = status == 404 or status == 403
    results.append(ok)
    print(f"{'PASS' if ok else 'FAIL'} | alice: çakışan batch atomik geri alındı (c10 yok): status={status}")

    invalid_code_writes = [
        _write_doc("communities/c11", _community_fields("Geçersiz", "12345A", "alice"),
                   current_document_exists=False),
        _write_doc("join_codes/12345A", _join_code_fields("c11", "Geçersiz", "alice"),
                   current_document_exists=False),
        _write_doc("community_members/c11_alice", _member_fields("alice", "c11", "Geçersiz", "admin"),
                   current_document_exists=False),
    ]
    status, _ = _commit("alice", invalid_code_writes)
    ok = status == 403
    results.append(ok)
    print(f"{'PASS' if ok else 'FAIL'} | alice: rakam olmayan join_code batch reddedilir: status={status} beklenen=403")

    # ---------------------------------------------------------------
    # Silme kuralları ve !exists dalının kaldırıldığının ispatı
    # ---------------------------------------------------------------
    _check(results, "bob (üye): kurucuyu (c1_alice) silemez", "DELETE", "community_members/c1_alice", None, "bob", 403)
    _check(results, "alice (kurucu): bob'u çıkarır", "DELETE", "community_members/c1_bob", None, "alice", 200)
    _check(results, "bob: yeniden c1'e katılır", "PATCH", "community_members/c1_bob",
           {"fields": _member_fields("bob", "c1", "Ev", "member", "123456")}, "bob", 200)
    _check(results, "bob: kendi üyeliğinden ayrılır", "DELETE", "community_members/c1_bob", None, "bob", 200)
    _check(results, "carol: c1'e katılır", "PATCH", "community_members/c1_carol",
           {"fields": _member_fields("carol", "c1", "Ev", "member", "123456")}, "carol", 200)
    _check(results, "bob: carol'u silemez (üye, kurucu değil)", "DELETE", "community_members/c1_carol", None, "bob", 403)
    _check(results, "alice (kurucu): carol'u çıkarır", "DELETE", "community_members/c1_carol", None, "alice", 200)
    _check(results, "bob: join_codes/123456 silemez", "DELETE", "join_codes/123456", None, "bob", 403)

    # Eski kuraldaki !exists dalı kaldırıldı: topluluk yokken üçüncü kişi silemez.
    _request("PATCH", _path("communities/c3"), {"fields": _community_fields("Silinmiş", "333333", "alice")}, "owner")
    _request("PATCH", _path("community_members/c3_bob"),
             {"fields": _member_fields("bob", "c3", "Silinmiş", "member")}, "owner")
    _request("DELETE", _path("communities/c3"), None, "owner")
    _check(results, "carol: topluluk yokken başkasının üyeliğini silemez (!exists dalı yok)", "DELETE",
           "community_members/c3_bob", None, "carol", 403)
    _check(results, "bob: topluluk yokken kendi üyeliğini siler", "DELETE",
           "community_members/c3_bob", None, "bob", 200)

    # Kurucunun tam silme sırası (repository ile aynı adımlar):
    c4_writes = [
        _write_doc("communities/c4", _community_fields("Silinecek", "444444", "alice"),
                   current_document_exists=False),
        _write_doc("join_codes/444444", _join_code_fields("c4", "Silinecek", "alice"),
                   current_document_exists=False),
        _write_doc("community_members/c4_alice", _member_fields("alice", "c4", "Silinecek", "admin"),
                   current_document_exists=False),
    ]
    status, _ = _commit("alice", c4_writes)
    ok = status == 200
    results.append(ok)
    print(f"{'PASS' if ok else 'FAIL'} | alice: c4 kurulumu (batch): status={status} beklenen=200")
    _check(results, "alice: c4 item ekle", "PATCH", "items/c4_item",
           {"fields": _item_fields("c4_item", "c4", "Silinecek ürün")}, "alice", 200)
    _check(results, "alice: c4 item sil", "DELETE", "items/c4_item", None, "alice", 200)
    _check(results, "alice: join_codes/444444 sil (kurucu)", "DELETE", "join_codes/444444", None, "alice", 200)
    _check(results, "alice: community_members/c4_alice sil", "DELETE", "community_members/c4_alice", None, "alice", 200)
    _check(results, "alice: communities/c4 sil (kurucu)", "DELETE", "communities/c4", None, "alice", 200)

    print(f"SONUÇ: {sum(results)}/{len(results)} geçti")
    return 0 if all(results) else 1


if __name__ == "__main__":
    sys.exit(main())
