"""Faz-2 veri backfill scripti (#005b-2).

Eski (Faz-1) veriyi Faz-2 şemasına taşır:
- `communities/{id}.join_code` -> `join_codes/{code}` (çakışma/eksik durumlarda uyarır)
- `community_members/{rastgeleId}` -> `community_members/{community_id}_{user_id}`
  (aynı üyelik için birden fazla kayıt varsa `admin` rolü öncelikli birleştirir)

Güvenlik kuralları:
- Varsayılan mod `--dry-run`'dır; yazma/silme yalnızca `--apply` ile yapılır.
- Deterministik üyelik belgesi başarıyla yazılmadan eski belge silinmez.
- Deterministik ID'li belgeler silinmez (tam idempotent).
- Tüm listelemeler `nextPageToken` sayfalamasını takip eder.
- Prod token'ı yalnızca `FIRESTORE_ACCESS_TOKEN` ortam değişkeninden okunur.

Kullanım:
    # Emülatör (varsayılan): proje demo-neon, host 127.0.0.1:8181
    python tools/migrate_faz2.py            # dry-run
    python tools/migrate_faz2.py --apply

    # Prod (kullanıcı çalıştırır):
    set FIRESTORE_ACCESS_TOKEN=...          # ve FIRESTORE_PROJECT_ID / --project
    python tools/migrate_faz2.py --prod
    python tools/migrate_faz2.py --prod --apply
"""

import argparse
import json
import os
import re
import sys
import urllib.error
import urllib.parse
import urllib.request

EMULATOR_HOST = "127.0.0.1:8181"
EMULATOR_PROJECT = "demo-neon"
JOIN_CODE_RE = re.compile(r"^\d{6}$")


class RestError(RuntimeError):
    def __init__(self, status, message):
        super().__init__(f"HTTP {status}: {message}")
        self.status = status


class FirestoreRest:
    def __init__(self, project, prod=False, emulator_host=EMULATOR_HOST):
        self.project = project
        self.prod = prod
        if prod:
            token = os.environ.get("FIRESTORE_ACCESS_TOKEN")
            if not token:
                raise SystemExit(
                    "HATA: --prod için FIRESTORE_ACCESS_TOKEN ortam değişkeni gerekli."
                )
            self.doc_root = f"projects/{project}/databases/(default)/documents"
            self.base = f"https://firestore.googleapis.com/v1/{self.doc_root}"
            self.token = token
        else:
            self.doc_root = f"projects/{project}/databases/(default)/documents"
            self.base = f"http://{emulator_host}/v1/{self.doc_root}"
            self.token = "owner"

    def request(self, method, url, body=None):
        headers = {
            "Content-Type": "application/json",
            "Authorization": f"Bearer {self.token}",
        }
        data = json.dumps(body).encode("utf-8") if body is not None else None
        req = urllib.request.Request(url, data=data, headers=headers, method=method)
        try:
            with urllib.request.urlopen(req) as resp:
                raw = resp.read().decode("utf-8")
                return resp.status, (json.loads(raw) if raw else None)
        except urllib.error.HTTPError as exc:
            raw = exc.read().decode("utf-8")
            try:
                parsed = json.loads(raw)
            except json.JSONDecodeError:
                parsed = raw
            raise RestError(exc.code, parsed) from exc

    def list_collection(self, collection):
        """Koleksiyondaki tüm belgeleri nextPageToken sayfalamasıyla getirir."""
        documents = []
        page_token = None
        while True:
            query = {"pageSize": "300"}
            if page_token:
                query["pageToken"] = page_token
            url = f"{self.base}/{collection}?{urllib.parse.urlencode(query)}"
            _, body = self.request("GET", url)
            if not isinstance(body, dict):
                break
            documents.extend(body.get("documents", []))
            page_token = body.get("nextPageToken")
            if not page_token:
                break
        return documents

    def get_doc(self, path):
        try:
            _, body = self.request("GET", f"{self.base}/{path}")
            return body
        except RestError as exc:
            if exc.status == 404:
                return None
            raise

    def patch_doc(self, path, fields, update_mask=None):
        query = ""
        if update_mask:
            query = "?" + urllib.parse.urlencode(
                [("updateMask.fieldPaths", f) for f in update_mask]
            )
        return self.request(
            "PATCH", f"{self.base}/{path}{query}", {"fields": fields}
        )

    def delete_doc(self, path):
        return self.request("DELETE", f"{self.base}/{path}")


def _doc_id_from_name(name):
    return name.rsplit("/", 1)[-1]


def _decode_value(value):
    if "stringValue" in value:
        return value["stringValue"]
    if "integerValue" in value:
        return int(value["integerValue"])
    if "doubleValue" in value:
        return float(value["doubleValue"])
    if "booleanValue" in value:
        return value["booleanValue"]
    if "timestampValue" in value:
        return value["timestampValue"]
    if "nullValue" in value:
        return None
    if "arrayValue" in value:
        return [_decode_value(v) for v in value["arrayValue"].get("values", [])]
    if "mapValue" in value:
        return {
            k: _decode_value(v) for k, v in value["mapValue"].get("fields", {}).items()
        }
    return value


def _decode_fields(document):
    return {
        key: _decode_value(value)
        for key, value in (document.get("fields") or {}).items()
    }


def _str_field(value):
    return {"stringValue": value}


def _build_plan(rest):
    """Salt okunur plan üretir: {join_writes, member_groups, warnings, stats}."""
    warnings = []

    def warn(message):
        warnings.append(message)

    communities = {}
    for doc in rest.list_collection("communities"):
        doc_id = _doc_id_from_name(doc["name"])
        communities[doc_id] = _decode_fields(doc)

    existing_join_codes = {}
    for doc in rest.list_collection("join_codes"):
        existing_join_codes[_doc_id_from_name(doc["name"])] = _decode_fields(doc)

    members = {}
    for doc in rest.list_collection("community_members"):
        doc_id = _doc_id_from_name(doc["name"])
        members[doc_id] = _decode_fields(doc)

    # join_codes: aynı kodu kullanan birden fazla topluluk varsa çakışma.
    code_to_communities = {}
    for community_id, data in communities.items():
        code = data.get("join_code")
        if isinstance(code, str) and JOIN_CODE_RE.match(code):
            code_to_communities.setdefault(code, []).append(community_id)

    join_writes = []
    for code in sorted(code_to_communities):
        owners = code_to_communities[code]
        if len(owners) > 1:
            warn(
                f"join_code çakışması: {code} -> {', '.join(sorted(owners))}; "
                "join_codes belgesi oluşturulmadı"
            )
            continue
        community_id = owners[0]
        data = communities[community_id]
        existing = existing_join_codes.get(code)
        if existing is not None:
            if existing.get("community_id") != community_id:
                warn(
                    f"join_codes/{code} zaten farklı topluluğa ait "
                    f"({existing.get('community_id')!r}); üzerine yazılmadı"
                )
            continue
        fields = {
            "community_id": community_id,
            "community_name": str(data.get("name") or "İsimsiz Grup"),
            "created_by": str(data.get("created_by") or ""),
        }
        join_writes.append((code, fields))

    for community_id, data in communities.items():
        code = data.get("join_code")
        if not isinstance(code, str) or not JOIN_CODE_RE.match(code):
            warn(
                f"communities/{community_id} için geçersiz/eksik join_code: {code!r}; "
                "join_codes atlandı"
            )

    # community_members: (community_id, user_id) bazında birleştir.
    grouped = {}
    for doc_id, data in members.items():
        community_id = data.get("community_id")
        user_id = data.get("user_id")
        if not isinstance(community_id, str) or not community_id:
            warn(f"community_members/{doc_id}: community_id eksik; atlandı")
            continue
        if not isinstance(user_id, str) or not user_id:
            warn(f"community_members/{doc_id}: user_id eksik; atlandı")
            continue
        grouped.setdefault((community_id, user_id), []).append((doc_id, data))

    member_groups = []
    for (community_id, user_id), entries in sorted(grouped.items()):
        target_id = f"{community_id}_{user_id}"
        if len(entries) > 1:
            warn(
                f"çoklu üyelik kaydı birleştiriliyor: {community_id}/{user_id} -> "
                f"{', '.join(sorted(doc_id for doc_id, _ in entries))}"
            )

        def pick(field, prefer_admin=False):
            values = [
                data.get(field)
                for _, data in entries
                if isinstance(data.get(field), str) and data.get(field) != ""
            ]
            if not values:
                return None
            if prefer_admin and "admin" in values:
                return "admin"
            return values[0]

        role = pick("role", prefer_admin=True) or "member"
        community_data = communities.get(community_id, {})
        join_code = pick("join_code")
        if not join_code:
            community_code = community_data.get("join_code")
            if isinstance(community_code, str) and JOIN_CODE_RE.match(community_code):
                join_code = community_code

        target_fields = {
            "user_id": user_id,
            "community_id": community_id,
            "role": role,
        }
        optional = {
            "email": pick("email"),
            "full_name": pick("full_name"),
            "community_name": pick("community_name") or community_data.get("name"),
            "join_code": join_code,
        }
        for key, value in optional.items():
            if isinstance(value, str) and value != "":
                target_fields[key] = value

        existing_target = members.get(target_id)
        existing_values = existing_target or {}
        needs_write = existing_target is None or any(
            existing_values.get(key) != value for key, value in target_fields.items()
        )

        legacy_ids = [
            doc_id for doc_id, _ in entries if doc_id != target_id
        ]
        member_groups.append({
            "target_id": target_id,
            "fields": target_fields,
            "needs_write": needs_write,
            "legacy_ids": legacy_ids,
        })

    stats = {
        "communities": len(communities),
        "member_docs": len(members),
        "join_codes_writes": len(join_writes),
        "member_targets": len(member_groups),
        "member_writes": sum(1 for g in member_groups if g["needs_write"]),
        "legacy_deletes": sum(len(g["legacy_ids"]) for g in member_groups),
        "warnings": len(warnings),
    }
    return {
        "join_writes": join_writes,
        "member_groups": member_groups,
        "warnings": warnings,
        "stats": stats,
        "communities": len(communities),
        "member_docs": len(members),
    }


def _encode_fields(fields):
    encoded = {}
    for key, value in fields.items():
        if value is None:
            encoded[key] = {"nullValue": None}
        elif isinstance(value, bool):
            encoded[key] = {"booleanValue": value}
        else:
            encoded[key] = {"stringValue": str(value)}
    return encoded


def _print_plan(plan, apply_mode):
    stats = plan["stats"]
    mode = "APPLY" if apply_mode else "DRY-RUN"
    print(f"[migrate_faz2] mod={mode} proje hedefi hazır")
    print(
        f"Özet: communities={stats['communities']} member_docs={stats['member_docs']} "
        f"join_codes_yazılacak={stats['join_codes_writes']} "
        f"üyelik_hedefi={stats['member_targets']} "
        f"üyelik_yazılacak={stats['member_writes']} "
        f"legacy_silinecek={stats['legacy_deletes']} "
        f"uyarı={stats['warnings']}"
    )
    for message in plan["warnings"]:
        print(f"UYARI: {message}")
    if not apply_mode:
        for code, _ in plan["join_writes"]:
            print(f"PLAN: join_codes/{code} oluşturulacak")
        for group in plan["member_groups"]:
            if group["needs_write"]:
                print(f"PLAN: yazılacak community_members/{group['target_id']}")
            for legacy_id in group["legacy_ids"]:
                print(f"PLAN: silinecek community_members/{legacy_id}")


def main(argv=None):
    parser = argparse.ArgumentParser(description="Faz-2 Firestore veri backfill")
    parser.add_argument("--apply", action="store_true", help="yazma/silme yap")
    parser.add_argument(
        "--prod",
        action="store_true",
        help="Firestore prod API + FIRESTORE_ACCESS_TOKEN ortam değişkeni",
    )
    parser.add_argument(
        "--project",
        default=None,
        help="Firebase proje ID (varsayılan emülatör: demo-neon; prod: FIRESTORE_PROJECT_ID)",
    )
    parser.add_argument(
        "--emulator-host",
        default=EMULATOR_HOST,
        help=f"Emülatör host:port (varsayılan {EMULATOR_HOST})",
    )
    args = parser.parse_args(argv)

    project = args.project
    if not project:
        project = (
            os.environ.get("FIRESTORE_PROJECT_ID")
            if args.prod
            else EMULATOR_PROJECT
        )
    if args.prod and not project:
        raise SystemExit(
            "HATA: --prod için --project veya FIRESTORE_PROJECT_ID gerekli."
        )

    rest = FirestoreRest(project, prod=args.prod, emulator_host=args.emulator_host)
    plan = _build_plan(rest)
    _print_plan(plan, args.apply)
    if not args.apply:
        return 0

    errors = 0
    for code, fields in plan["join_writes"]:
        try:
            rest.patch_doc(f"join_codes/{code}", _encode_fields(fields))
            print(f"YAZILDI: join_codes/{code}")
        except RestError as exc:
            errors += 1
            print(f"HATA: join_codes/{code} yazılamadı: {exc}", file=sys.stderr)

    deleted = 0
    written = 0
    for group in plan["member_groups"]:
        target_id = group["target_id"]
        if group["needs_write"]:
            try:
                rest.patch_doc(
                    f"community_members/{target_id}",
                    _encode_fields(group["fields"]),
                    update_mask=list(group["fields"].keys()),
                )
                written += 1
                print(f"YAZILDI: community_members/{target_id}")
            except RestError as exc:
                errors += 1
                print(
                    f"HATA: community_members/{target_id} yazılamadı: {exc}; "
                    "legacy kayıtlar silinmedi",
                    file=sys.stderr,
                )
                continue

        # Deterministik belge hazır; şimdi legacy (farklı ID'li) kayıtları sil.
        for legacy_id in group["legacy_ids"]:
            try:
                rest.delete_doc(f"community_members/{legacy_id}")
                deleted += 1
                print(f"SİLİNDİ: community_members/{legacy_id}")
            except RestError as exc:
                errors += 1
                print(
                    f"HATA: community_members/{legacy_id} silinemedi: {exc}",
                    file=sys.stderr,
                )

    print(
        f"[migrate_faz2] tamamlandı: yazılan_üye={written} silinen_legacy={deleted} "
        f"hata={errors}"
    )
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main())
