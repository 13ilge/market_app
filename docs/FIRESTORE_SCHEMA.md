# Firestore Şema Sözleşmesi ve Koleksiyon Envanteri

Bu belge **Faz-2 güvenlik kuralları** (`firestore.rules`), index tanımları
(`firestore.indexes.json`), repository katmanı (`lib/repositories/`) ve veri göçü
(`tools/migrate_faz2.py`) için tek referanstır. (#005a Faz-1 → #005b-1 repository →
#005b-2 Faz-2 şema & kurallar)

## 1. Koleksiyon Envanteri (11 aktif + 2 kullanılmayan)

| Koleksiyon | Okuyanlar | Yazanlar | Belge ID / Alanlar |
| --- | --- | --- | --- |
| `users` | `userProvider` (tek canlı akış), `UserRepository` | `UserRepository` (create, `savePhotoUrl`/`clearLegacyPhoto64`) | `{uid}`: `full_name`, `name`, `email`, `created_at`, `last_updated`, `photoUrl` (tek fotoğraf kaynağı), legacy `photo_64` (yalnızca okunur/temizlenir) |
| `user_preferences` | `themeProvider` / `ThemeRepository` | `ThemeRepository` | `{uid}`: `user_id`, `is_dark_mode`, `last_updated` |
| `communities` | `communityProvider`, `CommunityRepository.getCommunity` | `CommunityRepository.createCommunityWithAdmin` (batch), `deleteCommunity` | `{autoId}`: `name`, `join_code`, `created_by` |
| `join_codes` | `CommunityRepository.findCommunityByJoinCode` | `createCommunityWithAdmin` (batch), `deleteCommunity` | `{6 haneli kod}`: `community_id`, `community_name`, `created_by` |
| `community_members` | `myMembershipsProvider`, `communityMembersProvider` | `createCommunityWithAdmin` (batch), `joinCommunity`, `kickMember`, `leaveCommunity`, `deleteCommunity` | **Deterministik** `{communityId}_{uid}`: `user_id`, `email`, `full_name`, `community_id`, `community_name`, `role`, `join_code` (member create'te zorunlu) |
| `items` | `todoStreamProvider`, `background_service` | `TodoRepository`, `CommunityRepository.deleteCommunity`, `background_service` | `{autoId}`: `title`, `isDone`, `category`, `communityId`, `addedBy`, `timestamp` |
| `activity_logs` | `background_service` | `TodoRepository` (`addActivityLog`, yalnızca grup listeleri) | `{autoId}`: `community_id`, `user_id`, `user_name`, `action`, `item_title`, `timestamp` |
| `markets` | `CatalogRepository`, `background_service` | `seed_service` (Admin/Console önerilir) | `osm_{type}_{id}`: `name`, `lat`, `lng`, `source`, `type` |
| `categories` | `activeCategoriesProvider` | `seed_service` | `{autoId}`: `name`, `created_at`, `is_active` |
| `recipes` | `recipesProvider` | `seed_service` | `{autoId}`: `title`, `ingredients`, `description` |
| `app_settings` | (UI okuyucusu yok; config/min_version için aktif) | `seed_service` | `config`: `min_version`, `maintenance_mode`, `welcome_message` |
| `feedbacks` *(kullanılmayan)* | yok | yok (kurallar kapalı) | — |
| `usage_stats` *(kullanılmayan)* | yok | yok (kurallar kapalı) | — |

### Alan Adı Notları

- `items.communityId` (camelCase) ↔ `activity_logs.community_id` / `community_members.community_id` (snake_case)
- `UserProfile.fromMap`: `full_name` öncelikli, boşsa `name` fallback; `displayName` getter.
- `users.photoUrl` tek fotoğraf kaynağıdır (Firebase Storage indirme URL'si).
  Legacy `photo_64` yeni yazımlarda kapalıdır; istemci lazy migration ile bir kez
  Storage'a taşır ve alanı siler (bkz. Bölüm 4).
- `community_members` belge ID'si artık her yerde `CommunityRepository.memberDocId(communityId, userId)` = `{communityId}_{userId}`.

## 2. Sorgu / Index Eşlemesi

| Koleksiyon | Sorgu | Kod | Bileşik Index |
| --- | --- | --- | --- |
| `activity_logs` | `where('community_id', whereIn)` + `orderBy('timestamp', desc)` + `limit(1)` | `background_service.dart` | `community_id` ASC, `timestamp` DESC |
| `items` | `where('communityId', ==)` + `orderBy('timestamp', desc)` | `todo_repository.dart` | `communityId` ASC, `timestamp` DESC |
| `items` | `where('communityId', whereIn)` + `where('category', ==)` + `where('isDone', ==)` + `limit(1)` | `background_service.dart` | `communityId` ASC, `category` ASC, `isDone` ASC |

- `community_members` `where('user_id', ==)` (kendi üyelikleri) ve `where('community_id', ==)`
  (üye listesi) tek alanlı index'lerle karşılanır.
- `join_codes` yalnızca `doc(code).get()` (doğrudan okuma); sorgu/list yoktur.
- `background_service.dart` içindeki `_firestoreWhereInLimit = 10`: Faz-2 kurallarında
  istek/sorgu başına en fazla 10 `exists()/get()` çağrısı sınırına uyum içindir.
  `activity_logs` listener'ı ilk 10 grubu dinler; `items` sorgusu tüm grupları 10'luk
  parçalara bölerek kontrol eder.

## 3. Faz-2 Güvenlik Kuralları (`firestore.rules`)

Tasarım ilkesi: **üyelik tabanlı katı izolasyon**. Tüm yollar varsayılan olarak reddedilir
(`/{document=**}` → `false`).

Yardımcılar:
- `isMember(cid)` → `community_members/{cid}_{uid}` üzerinde `exists()` (1 lookup)
- `isCommunityCreator(cid)` → `communities/{cid}` var ve `created_by == uid` (`exists` + `get`)
- `isListAuthorized(cid)` → `cid == uid || isMember(cid)` (kişisel liste veya üyelik)

| Koleksiyon | Okuma | Yazma |
| --- | --- | --- |
| `users/{uid}` | Yalnızca sahibi (`get`); `list` kapalı | Sahibi; `full_name`/`name`/`email` null veya tip/boyut sınırlı; `photoUrl` ≤ 2048 ve `^https?://` (veya boş); **yeni `photo_64` yazımı kapalı** (create'te hiç olamaz; update'te legacy alan değişmeden durabilir veya `FieldValue.delete()` ile temizlenebilir) |
| `user_preferences/{uid}` | Yalnızca sahibi; `list` kapalı | Sahibi; `is_dark_mode` bool, `user_id == uid` |
| `markets`, `categories`, `recipes`, `app_settings` | Oturumlu kullanıcı | `write: false` |
| `feedbacks`, `usage_stats` | Kapalı | Kapalı |
| `join_codes/{code}` | `get`: oturumlu kullanıcı (kod davet sırrıdır); `list`: kapalı | `create`: yalnızca topluluk kurucusu, kod `^[0-9]{6}$`, `getAfter(communities).created_by == uid` ve `join_code == code`; `update: false`; `delete`: kurucu (belge varken) |
| `communities/{id}` | `get`: üye veya kurucu; `list`: kapalı | `create`: kurucu + ad/join_code doğrulaması; `update`/`delete`: `created_by == uid` |
| `community_members/{memberId}` | Üyenin kendisi, aynı topluluğun üyesi veya topluluk kurucusu | `create`: `memberId == {community_id}_{uid}`; `admin` rolü yalnızca kurucu (deterministik üyelik + `getAfter(communities)`), `member` rolü yalnızca `join_code` topluluğun güncel koduyla eşleşirse; `update: false`; `delete`: kendi üyeliği veya topluluk kurucusu |
| `items/{id}` | `isListAuthorized(communityId)` (kişisel `communityId == uid` veya üye) | `create`: aynı yetki + alan doğrulaması (`title` 1–200, `category`/`communityId` string, `isDone` bool); `update`: aynı yetki + `communityId` değiştirilemez + `isDone` bool; `delete`: aynı yetki |
| `activity_logs/{id}` | Yalnızca ilgili topluluğun üyesi (`whereIn` sorgusu da üyelik ister) | `create`: üye + `user_id == uid` + `action == 'add'` + `item_title` string; `update`/`delete`: kapalı |

**Önemli kural notları:**
- Eski `community_members` geçici `!exists(communities/...)` silme dalı **kaldırıldı**;
  silme sırası artık `items → join_codes → community_members (kurucu en sonda) → communities`.
- `community_members` okuma/silme kurallarında `isCommunityCreator` fallback'i vardır;
  `items` ve `activity_logs` kurallarında yoktur (10 lookup sınırı nedeniyle yalnızca 1 `exists()`).
- `activity_logs` ve `items` list sorguları emülatörde `:runQuery` ile doğrulandı
  (üye → 200, üye değil → 403, 10 elemanlı `IN` → 200).

## 4. Profil Fotoğrafı Storage Sözleşmesi (`storage.rules` — `#005b-3`)

- **Yol:** sabit `profile_photos/{uid}/avatar.jpg` (sürümlü ad yok; her yüklemede
  `getDownloadURL()` token'ı yenilenir, `NetworkImage` önbelleği kırılır, yetim dosya
  birikmez).
- **Kurallar (`storage.rules`):**
  - `read`: yalnızca sahibi (`request.auth.uid == uid`).
  - `create, update`: sahibi + boş olmayan dosya + `size <= 2 MB` +
    `contentType.matches('image/(jpeg|png|webp)')`.
  - `delete`: sahibi (ayrı kural; `write` tek başına silmeyi kırar).
  - Diğer tüm yollar reddedilir; `{fileName}` wildcard yok (kotayı şişirecek rastgele
    dosya adları engellenir).
- **İstemci akışı:** `ProfilePhotoRepository.uploadProfilePhoto` (magic bytes'tan
  MIME tespiti + `maxProfilePhotoBytes = 2 MB` ön kontrolü) → `putData` →
  `getDownloadURL`; `UserNotifier.uploadProfilePhoto` → `UserRepository.savePhotoUrl`
  (`photoUrl` yaz + `photo_64` sil + `last_updated`).
- **Lazy client migration:** Firestore'daki `photoUrl` boş/null ve `photo_64` doluysa
  `UserNotifier` oturum başına **bir kez** decode → Storage'a yükle → `savePhotoUrl`;
  hata/bozuk Base64'te `debugPrint` + fallback, aynı oturumda tekrar denenmez (sonraki
  açılışta bir kez daha denenir). `photoUrl` zaten dolu ve `photo_64` duruyorsa upload
  yapmadan yalnızca `clearLegacyPhoto64` çağrılır.
- **UI:** `photoUrl` doluysa `NetworkImage(photoUrl)`; değilse legacy `photoBytes`
  `MemoryImage`; ikisi de yoksa ikon/baş harf. `CircleAvatar.onBackgroundImageError`
  yalnızca `backgroundImage != null` iken bağlanır.
- **Emülatör testi:** `tools/storage_rules_smoke.py` — 14/14 (anonim red, sahip
  upload/read/delete, başka kullanıcı reddi, farklı dosya adı reddi, `text/plain` reddi,
  >2 MB reddi, PNG güncelleme).
- **Deploy (kullanıcı tarafında):** `firebase deploy --only storage` (veya
  `--only firestore:rules,firestore:indexes,storage`). `.firebaserc` yoktur.

## 5. Veri Göçü (Backfill) ve Cutover

`tools/migrate_faz2.py` eski Faz-1 verisini Faz-2 şemasına taşır:

- `communities/{id}.join_code` → `join_codes/{code}` (eksik/geçersiz kod ve aynı kodu
  kullanan birden fazla topluluk/mevcut `join_codes` çakışması sessizce üzerine yazılmaz;
  açık `UYARI:` raporlanır).
- `community_members/{rastgeleId}` → `community_members/{community_id}_{user_id}`
  (aynı üyelik için birden fazla kayıt varsa `admin` rolü öncelikli birleştirilir).
- Varsayılan mod **dry-run**; yazma/silme yalnızca `--apply` ile. Deterministik hedef
  belge yazılmadan legacy kayıt silinmez; deterministik ID'li belge silinmez (idempotent).
- REST listelemeleri `nextPageToken` sayfalaması kullanır. Prod token'ı yalnızca
  `FIRESTORE_ACCESS_TOKEN` ortam değişkeninden okunur (`--prod`; varsayılan hedef emülatör).

```powershell
# Emülatörde (JDK 21 gerekir):
$env:JAVA_HOME = 'C:\Program Files\Java\jdk-21'
$env:Path = "$env:JAVA_HOME\bin;$env:Path"
firebase emulators:exec --only firestore --project demo-neon `
  "python tools/firestore_rules_smoke.py"
firebase emulators:exec --only firestore --project demo-neon `
  "python tools/migrate_faz2_smoke.py"

# Prod cutover (kullanıcı tarafından, kısa bakım penceresinde):
$env:FIRESTORE_PROJECT_ID = '<proje-id>'
$env:FIRESTORE_ACCESS_TOKEN = '<access-token>'
python tools/migrate_faz2.py --prod              # dry-run, raporu incele
python tools/migrate_faz2.py --prod --apply      # idempotent backfill
firebase deploy --only firestore:rules,firestore:indexes
# ardından yeni uygulama sürümünü (Faz-2 repository + join_codes) yayınla
```

**Breaking cutover gerçeği:** Yeni uygulama Faz-1 kurallarında çalışmaz
(`join_codes` Faz-1'de varsayılan reddedilir); eski uygulama Faz-2 kurallarında kırılır
(rastgele üyelik ID'leri + `communities.where('join_code')` sorgusu). Bu nedenle prod
geçişi mutlaka **idempotent backfill (dry-run → apply) → Faz-2 rules/indexes deploy →
yeni uygulama yayını** sırasıyla, kısa bir cutover/bakım penceresinde yapılmalıdır.
`firebase deploy` ve prod script çalıştırma kullanıcıya aittir (`.firebaserc` yok).

## 6. Doğrulama Durumu ve Kalan Teknik Borç

**Doğrulama (`#005b-3` sonrası):**
- `tools/firestore_rules_smoke.py` (Faz-2 + Storage profil kuralları): **81/81 geçti**
  (`photo_64` yeni yazım reddi, legacy alan dururken güncelleme, `photoUrl` + legacy
  temizleme, `data:image/...` reddi, create'te `photo_64` reddi dahil).
- `tools/storage_rules_smoke.py`: **14/14 geçti**.
- `tools/migrate_faz2_smoke.py`: **46/46 geçti** (değişmedi, yeniden doğrulandı).
- Dart: `flutter test` **23/23 yeşil**; `flutter analyze` 0 hata (dokunulmayan
  `todo_list_view.dart`'ta 2 uyarı).

**Eski doğrulama (`#005b-2`):**
- `tools/firestore_rules_smoke.py` (Faz-2): **76/76 geçti** — anonim erişim reddi,
  kullanıcı izolasyonu, join_codes `get`/`list`, deterministik ID zorlaması, yanlış/doğru
  `join_code`, kendini admin ekleme engeli, `:runQuery` list sorguları (`user_id`,
  `community_id`, `items` kişisel/topluluk, 10 elemanlı `IN` sınırı, `activity_logs`
  `whereIn`+`orderBy`), atomik batch + join_code çakışması, `!exists` dalının kalktığı
  silme testi ve kurucunun tam silme sırası.
- `tools/migrate_faz2_smoke.py`: **46/46 geçti** — legacy veri → dry-run (sıfır yazma) →
  apply (deterministik dokümanlar + join_codes, legacy silme, admin öncelikli birleştirme,
  çakışma uyarıları) → ikinci apply (tam idempotent) → Faz-2 kurallarıyla erişim.
- Dart: `flutter test` **19/19 yeşil**; `flutter analyze` 0 hata (dokunulmayan
  `todo_list_view.dart`'ta 2 uyarı).

**Kalan borçlar / bilinçli ertelenenler:**

| Konu | Durum / Sonraki adım |
| --- | --- |
| Storage rules + Firestore `photo_64` kilidi deploy | Kullanıcı tarafında: `firebase deploy --only storage` + firestore rules/indexes; emülatörde doğrulandı |
| Pasif hesapların legacy `photo_64` alanı | Lazy client migration yalnızca kullanıcı giriş yapınca çalışır; hiç giriş yapmayan hesaplarda alan kalır (doküman notu; ayrı Admin script yok) |
| Rules/index deploy ve prod backfill | Kullanıcı tarafında, cutover sırası yukarıda; bu ortamda yalnızca emülatör testi yapıldı |
| Gerçek cihaz/Firebase runtime doğrulaması | Yapılmadı (Auth akışı, arka plan servisi, bildirimler, gerçek Firestore) |
| Client seed (`SEED_FIRESTORE`) | Faz-2'de katalog `write:false`; seed Admin SDK/Console ile yapılmalı |
| `activity_logs` listener'ı ilk 10 grup | `whereIn`/exists limiti; >10 grup bildirimi kapsanmaz, `items` sorgusu 10'luk chunk'larla tüm grupları gezer |
| `autoStart: true` foreground bildirimi | Oturum kapatılsa da görünmeye devam eder (bilinçli feragat) |
| `AuthScreen._submit` / repository hata yönetimi | `#005b-1`'de `FirebaseException` + try/catch eklendi; UI mesajları genel |
| `login_screen.dart` | Silindi (#004) |
| Dokunulmayan `todo_list_view.dart` 2 uyarı | Ayrı temizlik görevi |
