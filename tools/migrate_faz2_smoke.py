"""Faz-2 backfill scripti (`migrate_faz2.py`) emülatör smoke testi (#005b-2).

Çalıştırmak için:

    firebase emulators:exec --only firestore --project demo-neon \
        "python tools/migrate_faz2_smoke.py"

Test akışı:
1) Emülatöre legacy (rastgele ID'li üyelik + join_codes'suz topluluk) veri yazar.
2) `migrate_faz2.py` dry-run -> hiç yazma/silme olmadığını doğrular.
3) `migrate_faz2.py --apply` -> deterministik belgeler + join_codes oluşur,
   legacy rastgele belgeler silinir, deterministik belgeler korunur.
4) İkinci `--apply` -> tam idempotent (0 yazma, 0 silme).
5) Faz-2 kurallarıyla (alice/bob/carol token'ları) migre veriye erişim doğrulanır.
"""

import os
import subprocess
import sys
from pathlib import Path

from firestore_rules_smoke import (
    RUN_QUERY_URL,
    _field_filter,
    _member_fields,
    _path,
    _request,
)

MIGRATE = Path(__file__).with_name("migrate_faz2.py")


def _base_request(method, path, body=None, uid=None):
    return _request(method, path, body, uid)


def _run_query(uid, collection_id, filters):
    sq = {"from": [{"collectionId": collection_id}], "limit": 20}
    sq["where"] = filters[0] if len(filters) == 1 else {
        "compositeFilter": {"op": "AND", "filters": filters}
    }
    return _request("POST", RUN_QUERY_URL, {"structuredQuery": sq}, uid)


def _patch_admin(path, fields):
    status, body = _request("PATCH", _path(path), {"fields": fields}, "owner")
    if status != 200:
        raise RuntimeError(f"hazırlık yazılamadı: {path} status={status} {body}")


def _assert(condition, message, results):
    results.append(bool(condition))
    print(f"{'PASS' if condition else 'FAIL'} | {message}")


def _run_migrate(apply_flag):
    env = os.environ.copy()
    env["PYTHONIOENCODING"] = "utf-8"
    cmd = [sys.executable, str(MIGRATE)]
    if apply_flag:
        cmd.append("--apply")
    proc = subprocess.run(
        cmd,
        capture_output=True,
        text=True,
        encoding="utf-8",
        errors="replace",
        env=env,
        cwd=str(MIGRATE.parent.parent),
    )
    return proc.returncode, proc.stdout + proc.stderr


def main() -> int:
    results = []

    # 1) Legacy veri (admin bypass)
    communities = {
        "L1": ("Legacy Ev", "555555", "alice"),
        "L2": ("Legacy İkinci", "666666", "bob"),
        "L3": ("Çakışma A", "777777", "alice"),
        "L4": ("Çakışma B", "777777", "dave"),
        "L5": ("Mevcut Çakışma", "888888", "alice"),
    }
    for cid, (name, code, creator) in communities.items():
        _patch_admin(
            f"communities/{cid}",
            {
                "name": {"stringValue": name},
                "join_code": {"stringValue": code},
                "created_by": {"stringValue": creator},
            },
        )

    # join_codes/888888 zaten farklı bir topluluğa ait -> üzerine yazılmamalı.
    _patch_admin(
        "join_codes/888888",
        {
            "community_id": {"stringValue": "baska"},
            "community_name": {"stringValue": "Baska"},
            "created_by": {"stringValue": "x"},
        },
    )

    legacy_members = {
        # L1/alice iki kayıt: admin öncelikli birleşmeli.
        "m_rand1": _member_fields("alice", "L1", "Legacy Ev", "admin"),
        "m_rand2": _member_fields("alice", "L1", "Legacy Ev", "member"),
        "m_rand3": _member_fields("bob", "L1", "Legacy Ev", "member"),
        "m_rand4": _member_fields("bob", "L2", "Legacy İkinci", "admin"),
        "m_rand5": _member_fields("bob", "L3", "Çakışma A", "member"),
    }
    for doc_id, fields in legacy_members.items():
        _patch_admin(f"community_members/{doc_id}", fields)

    # Zaten deterministik ID'li belge: silinmemeli, yeniden yazılmamalı.
    l3_alice_fields = _member_fields("alice", "L3", "Çakışma A", "admin", "777777")
    _patch_admin("community_members/L3_alice", l3_alice_fields)

    # 2) Dry-run: hiçbir şey yazılmamalı / silinmemeli.
    rc, out = _run_migrate(apply_flag=False)
    print(out)
    _assert(rc == 0, "dry-run çıkış kodu 0", results)
    _assert("mod=DRY-RUN" in out, "dry-run modu", results)
    _assert("communities=5" in out, "plan: 5 topluluk", results)
    _assert("member_docs=6" in out, "plan: 6 üyelik belgesi", results)
    _assert("join_codes_yazılacak=2" in out, "plan: 2 join_codes (555555, 666666)", results)
    _assert("üyelik_hedefi=5" in out, "plan: 5 deterministik hedef", results)
    _assert("üyelik_yazılacak=4" in out, "plan: 4 üyelik yazımı", results)
    _assert("legacy_silinecek=5" in out, "plan: 5 legacy silme", results)
    _assert("join_code çakışması: 777777" in out, "plan: join_code 777777 çakışma uyarısı", results)
    _assert("join_codes/888888 zaten farklı" in out, "plan: mevcut join_codes 888888 uyarısı", results)
    _assert("m_rand1, m_rand2" in out, "plan: çoklu üyelik birleştirme uyarısı", results)

    _assert(_request("GET", _path("join_codes/555555"), None, "owner")[0] == 404,
            "dry-run: join_codes/555555 oluşturulmadı", results)
    _assert(_request("GET", _path("community_members/L1_alice"), None, "owner")[0] == 404,
            "dry-run: deterministik üye oluşturulmadı", results)
    _assert(_request("GET", _path("community_members/m_rand1"), None, "owner")[0] == 200,
            "dry-run: legacy üye silinmedi", results)

    # 3) Apply
    rc, out = _run_migrate(apply_flag=True)
    print(out)
    _assert(rc == 0, "apply çıkış kodu 0", results)
    _assert("yazılan_üye=4 silinen_legacy=5 hata=0" in out, "apply: 4 yazma, 5 silme, 0 hata", results)

    def admin_doc(path):
        status, body = _request("GET", _path(path), None, "owner")
        return status, body

    status, doc = admin_doc("join_codes/555555")
    _assert(status == 200 and doc["fields"]["community_id"]["stringValue"] == "L1",
            "apply: join_codes/555555 -> L1", results)
    status, doc = admin_doc("join_codes/666666")
    _assert(status == 200 and doc["fields"]["community_id"]["stringValue"] == "L2",
            "apply: join_codes/666666 -> L2", results)
    _assert(admin_doc("join_codes/777777")[0] == 404,
            "apply: çakışan join_codes/777777 oluşturulmadı", results)
    status, doc = admin_doc("join_codes/888888")
    _assert(status == 200 and doc["fields"]["community_id"]["stringValue"] == "baska",
            "apply: mevcut join_codes/888888 üzerine yazılmadı", results)

    status, doc = admin_doc("community_members/L1_alice")
    _assert(status == 200
            and doc["fields"]["role"]["stringValue"] == "admin"
            and doc["fields"]["join_code"]["stringValue"] == "555555",
            "apply: L1_alice (admin öncelikli birleşme + join_code)", results)
    status, doc = admin_doc("community_members/L1_bob")
    _assert(status == 200 and doc["fields"]["role"]["stringValue"] == "member",
            "apply: L1_bob oluşturuldu", results)
    status, doc = admin_doc("community_members/L2_bob")
    _assert(status == 200 and doc["fields"]["role"]["stringValue"] == "admin",
            "apply: L2_bob oluşturuldu", results)
    status, doc = admin_doc("community_members/L3_bob")
    _assert(status == 200 and doc["fields"]["join_code"]["stringValue"] == "777777",
            "apply: L3_bob oluşturuldu", results)
    status, doc = admin_doc("community_members/L3_alice")
    _assert(status == 200 and doc["fields"]["role"]["stringValue"] == "admin"
            and doc["fields"]["join_code"]["stringValue"] == "777777",
            "apply: deterministik L3_alice korundu", results)
    for legacy_id in legacy_members:
        _assert(admin_doc(f"community_members/{legacy_id}")[0] == 404,
                f"apply: legacy {legacy_id} silindi", results)

    # 4) İkinci apply: idempotency
    rc, out = _run_migrate(apply_flag=True)
    print(out)
    _assert(rc == 0, "ikinci apply çıkış kodu 0", results)
    _assert("join_codes_yazılacak=0" in out, "idempotent: join_codes yazımı 0", results)
    _assert("üyelik_yazılacak=0" in out, "idempotent: üyelik yazımı 0", results)
    _assert("legacy_silinecek=0" in out, "idempotent: legacy silme 0", results)
    _assert("yazılan_üye=0 silinen_legacy=0 hata=0" in out, "idempotent: apply 0/0/0", results)
    _assert(admin_doc("community_members/L3_alice")[0] == 200,
            "idempotent: L3_alice hâlâ mevcut", results)
    _assert(admin_doc("community_members/L1_alice")[0] == 200,
            "idempotent: L1_alice hâlâ mevcut", results)

    # 5) Faz-2 kurallarıyla migre veriye erişim
    status, _ = _base_request("GET", _path("community_members/L1_alice"), None, "alice")
    _assert(status == 200, "kural: alice kendi L1_alice belgesini okur", results)
    status, _ = _base_request("GET", _path("communities/L1"), None, "alice")
    _assert(status == 200, "kural: alice (kurucu) L1 topluluğunu okur", results)
    status, _ = _base_request("GET", _path("communities/L1"), None, "carol")
    _assert(status == 403, "kural: carol (üye değil) L1 topluluğunu okuyamaz", results)
    status, _ = _base_request("GET", _path("join_codes/555555"), None, "carol")
    _assert(status == 200, "kural: carol join_codes/555555 get yapabilir", results)
    status, _ = _base_request("GET", _path("community_members/m_rand1"), None, "alice")
    _assert(status in (403, 404), "kural: legacy m_rand1 belgesi erişilemez", results)

    status, body = _run_query(
        "bob",
        "community_members",
        [_field_filter("user_id", "EQUAL", {"stringValue": "bob"})],
    )
    count = (
        sum(1 for item in body if "document" in item)
        if status == 200 and isinstance(body, list)
        else None
    )
    _assert(status == 200 and count is not None and count >= 2,
            f"kural: bob'un üyelik sorgusu L1_bob + L2_bob + L3_bob döner (status={status}, sonuç={count})",
            results)

    # Migre edilmiş üyelikle item erişimi / yazımı
    status, _ = _base_request(
        "PATCH",
        _path("items/L1_test_item"),
        {"fields": {
            "title": {"stringValue": "Süt"},
            "category": {"stringValue": "Market"},
            "communityId": {"stringValue": "L1"},
            "isDone": {"booleanValue": False},
        }},
        "alice",
    )
    _assert(status == 200, "kural: alice (L1 üyesi) L1'e item ekler", results)
    status, _ = _base_request("GET", _path("items/L1_test_item"), None, "bob")
    _assert(status == 200, "kural: bob (L1 üyesi) L1 item'ını okur", results)
    status, _ = _base_request("GET", _path("items/L1_test_item"), None, "carol")
    _assert(status == 403, "kural: carol (üye değil) L1 item'ını okuyamaz", results)

    print(f"SONUÇ: {sum(results)}/{len(results)} geçti")
    return 0 if all(results) else 1


if __name__ == "__main__":
    sys.exit(main())
