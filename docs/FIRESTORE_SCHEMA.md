# Firestore Şema Sözleşmesi ve Koleksiyon Envanteri

Bu belge `#005a` kapsamında hazırlanan **Faz-1 güvenlik kuralları**
(`firestore.rules`), **index tanımları** (`firestore.indexes.json`) ve
**Faz-2 (#005b) hedef sözleşmesi** için tek referanstır.

## 1. Koleksiyon Envanteri (10 aktif + 2 kullanılmayan)

| Koleksiyon | Okuyanlar | Yazanlar | Alanlar |
| --- | --- | --- | --- |
| `users` | `profile_screen`, `community_drawer`, `todo_provider`, `user_provider` | `auth_screen` (create), `profile_screen` (`photo_64`, `email`, `name`, `last_updated`), `user_provider` (`photoUrl`) | `full_name` vs `name` (tutarsız), `email`, `created_at`, `last_updated`, `photo_64`, `photoUrl` |
| `user_preferences` | `theme_provider` | `theme_provider` | `user_id`, `is_dark_mode`, `last_updated` |
| `communities` | `community_drawer` (`join_code` sorgusu + grup bilgisi), `community_settings_screen` | `community_drawer` (create), `community_settings_screen` (delete) | `name`, `join_code`, `created_by` |
| `community_members` | `community_drawer`, `community_settings_screen`, `background_service` | `community_drawer` (`.add()`), `community_settings_screen` (kick/leave/delete) | `user_id`, `email`, `full_name`, `community_id`, `community_name`, `role` |
| `items` | `todo_provider`, `background_service` | `todo_provider` (add/update/delete), `community_settings_screen` (delete) | `title`, `isDone`, `category`, `communityId`, `addedBy`, `timestamp` |
| `activity_logs` | `background_service` | `todo_provider` (`addTodo`, yalnızca grup listeleri) | `community_id`, `user_id`, `user_name`, `action`, `item_title`, `timestamp` |
| `markets` | `map_screen`, `background_service` | `seed_service` | `name`, `lat`, `lng`, `source`, `type` |
| `categories` | `home_screen` (`is_active == true`) | `seed_service` | `name`, `created_at`, `is_active` |
| `recipes` | `recipes_screen` | `seed_service` | `title`, `ingredients`, `description` |
| `app_settings` | (şu an UI okuyucusu yok; config/min_version için aktif kabul edildi) | `seed_service` (`config` belgesi) | `min_version`, `maintenance_mode`, `welcome_message` |
| `feedbacks` *(kullanılmayan)* | yok | `seed_service` | `user_id`, `message`, `rating`, `timestamp` |
| `usage_stats` *(kullanılmayan)* | yok | `seed_service` | `event`, `platform`, `timestamp` |

### Bilinen Alan Adı Tutarsızlıkları

- `items.communityId` (camelCase) ↔ `activity_logs.community_id` / `community_members.community_id` (snake_case)
- `users.full_name` (auth/community/todo) ↔ `users.name` (profil ekranı yazımı, `user_provider` fallback)
- `users.photo_64` (profil/drawer, Firestore içinde Base64) ↔ `users.photoUrl` (`user_provider`)
- `community_members` doküman ID'si rastgele (`.add()`). Deterministik ID yok.

## 2. Sorgu / Index Eşlemesi

| Koleksiyon | Sorgu | Dosya | Bileşik Index |
| --- | --- | --- | --- |
| `activity_logs` | `where('community_id', whereIn)` + `orderBy('timestamp', desc)` + `limit(1)` | `background_service.dart` | `community_id` ASC, `timestamp` DESC |
| `items` | `where('communityId', ==)` + `orderBy('timestamp', desc)` | `todo_provider.dart` | `communityId` ASC, `timestamp` DESC |
| `items` | `where('communityId', whereIn)` + `where('category', ==)` + `where('isDone', ==)` + `limit(1)` | `background_service.dart` | `communityId` ASC, `category` ASC, `isDone` ASC |

Tek alanlı eşitlik/sıralama sorguları (`communities.join_code`, `community_members.community_id` +
`user_id`, `items.communityId`) otomatik index'lerle karşılanır. Bileşik index'ler
`firestore.indexes.json` içindedir.

## 3. Faz-1 Güvenlik Kararları (`firestore.rules`)

Tasarım ilkesi: **mevcut istemci kodu değişmeden deploy edilebilir (non-breaking)**
olmakla birlikte kritik açıkları kapatmak.

- **Varsayılan red:** tanımsız tüm yollar (`/{document=**}`) kapalı.
- **`users`:** yalnızca sahibi `get`/`create`/`update`/`delete`; `list` kapalı (e-posta ve
  Base64 fotoğraf sızıntısı engellendi). `photo_64` ≤ 750 000 karakter; opsiyonel alanlar
  (`name`, `full_name`, `email`, `photoUrl`, `photo_64`) `null` olarak yazılabilir
  (`profile_screen` `user.displayName` null olabildiği için).
- **`user_preferences`:** yalnızca sahibi; `list` kapalı; `is_dark_mode` bool,
  `user_id` sahip uid'si olmalı.
- **Katalog (`markets`, `categories`, `recipes`, `app_settings`):** oturumlu kullanıcı
  salt okunur, istemci yazımı kapalı (`allow write: if false`).
- **`feedbacks`, `usage_stats`:** tamamen kapalı (kullanılmayan / yalnızca seed).
- **`communities`:** oturumlu kullanıcı okuyabilir (`join_code` ile katılma sorgusu
  filtre olarak kurallara yansımadığı için Faz-1'de bilinçli açık). Oluşturma:
  `created_by == uid`, `name` 1–100 karakter, `join_code` 6 karakter.
  Güncelleme/silme: yalnızca `created_by == uid`.
- **`community_members`:** oturumlu kullanıcı okuyabilir. Oluşturma: `user_id == uid`;
  `role == 'member'` serbest, `role == 'admin'` yalnızca topluluğu oluşturan kişiye
  açık (kendini admin ekleme açığı kapalı). `update: false`.
  Silme: kendi üyeliği, topluluğu oluşturan kişi veya **topluluk belgesi artık yoksa**
  (mevcut `_deleteCommunity` silme sırası kırılmasın diye geçici dal, `TODO(#005b)`).
- **`items`:** oturumlu kullanıcı okuyabilir; oluşturma alan doğrulamalı (`title` 1–200,
  `category`/`communityId` string, `isDone` bool); güncellemede `communityId`
  değiştirilemez; silme oturumlu kullanıcıya açık (`TODO(#005b)`).
- **`activity_logs`:** oturumlu kullanıcı okuyabilir; oluşturma yalnızca
  `user_id == uid`, `action == 'add'`, `community_id`/`item_title` string
  (başkası adına sahte log/bildirim engeli); `update`/`delete` kapalı (denetim kaydı).

## 4. Faz-2 (#005b) Hedef Sözleşmesi — Açık Kalan Riskler

| Risk / Borç | Faz-1 Durumu | #005b Hedefi |
| --- | --- | --- |
| Grup üyeleri dışındaki kullanıcılar tüm `items`, `activity_logs`, `community_members`, `communities` kayıtlarını okuyabiliyor | Oturumlu okuma açık | `community_members/{communityId}_{uid}` deterministik ID; `exists()` ile üyelik kontrolü; kişisel liste `communityId == uid` |
| `join_code` taranabilir / topluluk listesi sızabilir | `communities` listesi oturumluya açık (katılma sorgusu için) | `join_codes/{code}` koleksiyonu: `allow get: if isSignedIn(); allow list: if false;`; `communities` okuması üyelere daraltılır |
| `_deleteCommunity` önce topluluğu silip sonra üyeleri/ürünleri siliyor | Geçici `!exists` dalı ile çalışıyor | Silme sırası: `items` → `community_members` → `communities`; geçici dal kaldırılır |
| Rules tek istekte en fazla **10** `exists()`/`get()` çağrısına izin verir | Faz-1'de `whereIn` 30 | `background_service.dart` içindeki `whereIn` parça boyutu ≤ 10'a çekilir |
| Seed istemci olarak katalog koleksiyonlarına yazıyor | Katalog `write: false` ile kapalı → istemci seed'i deploy sonrası çalışmaz | Seed Admin SDK / Firebase Console'dan çalıştırılır veya geçici bakım kuralıyla yapılır |
| Profil fotoğrafı Firestore'da Base64 (`photo_64`) | Boyut sınırı (750 000) ile kısıtlandı | Firebase Storage'a taşınır, Firestore'da yalnızca URL/`photoUrl` tutulur |
| `AuthScreen._submit` yalnızca `FirebaseAuthException` yakalıyor; `users.set` `FirebaseException` fırlatabilir | `#005a` kapsam dışı | `#005b` repository katmanında `FirebaseException` ele alınır |
| `userProvider` UI'da tüketilmiyor | `#005a` kapsam dışı | `#005b`'de tek veri kaynağı olarak `profile_screen`/`community_drawer` ile hizalanır |
| Yeni Firestore mesaj/dinleme sorguları | Rules + index'ler | Repository katmanı; tüm doğrudan Firestore çağrıları UI'dan çıkarılır |

## 5. Deploy ve Doğrulama Notları

- **Deploy (kullanıcı tarafından, proje seçiliyken):**
  ```bash
  firebase deploy --only firestore:rules,firestore:indexes
  ```
  Bu depoda `.firebaserc` yoktur; Firebase proje ID'si kullanıcıya aittir.
- **Doğrulama (`#005a`):** Kurallar **Firestore Emulator** üzerinde test edildi:
  `tools/firestore_rules_smoke.py` ile 20 senaryo (anonim erişim reddi, kullanıcı
  izolasyonu, `users` listesinin kapalılığı, katalog salt okunurluğu, kendini admin
  ekleme engeli, `items` `communityId` taşıma engeli, sahte `activity_logs` engeli,
  denetim kaydı silme engeli) **20/20 geçti**.
  ```powershell
  # firebase-tools 15.30.2 JDK 21 ister (makinedeki varsayılan Java 19 ise):
  $env:JAVA_HOME = 'C:\Program Files\Java\jdk-21'
  $env:Path = "$env:JAVA_HOME\bin;$env:Path"
  firebase emulators:exec --only firestore --project demo-neon `
    "python tools/firestore_rules_smoke.py"
  ```
  Emülatör portu `firebase.json` içinde `127.0.0.1:8181` olarak ayarlıdır.
- **Bilinen deploy etkisi:** Katalog koleksiyonlarına istemci yazımı kapandığı için
  `--dart-define=SEED_FIRESTORE=true` ile çalışan istemci seed'i deploy sonrası
  `PERMISSION_DENIED` alır. Seed yalnızca Admin SDK/Console ile yapılmalıdır.
