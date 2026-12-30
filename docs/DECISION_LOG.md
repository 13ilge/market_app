# Karar Günlüğü ve Aktif Görevler

Bu dosya Neon (kontrolcü) — DeepSeek (uygulayıcı) iş birliğindeki kararları, aktif
görevleri ve danışma geçmişini tutar. Biçim: [`NEON_PROTOCOL.md`](NEON_PROTOCOL.md).

## Karar Kaydı (ADR)

| ID | Tarih | Konu | Öneren | Karar | Gerekçe | Durum |
| --- | --- | --- | --- | --- | --- | --- |
| ADR-001 | 2026-12-30 | Neon'un kontrolcü, DeepSeek'in uygulayıcı olduğu 4 adımlı ajan sistemi | Neon | Onay (Neon direktifi) | Kullanıcı talebi: bu branch'te Neon ile ortak geliştirme, Neon kontrolcü | Uygulandı |
| ADR-002 | 2026-12-30 | Çalışma branch'i `neon-collab` | DeepSeek | Neon'a bildirildi (#001), kabul edildi | HEAD detached durumdaydı; çalışmanın izlenebilir bir branch'te olması için açıldı | Aktif |
| ADR-003 | 2026-12-30 | P0.1 seed ayrımı + P0.2 arka plan servisi maliyet/pil/veri sızıntısı düzeltmesi | DeepSeek | KOŞULLU ONAY (Neon revizyonlarıyla) | Başlangıçta her açılışta yıkıcı veri yazımı; arka planda tick başına pahalı ve kapsamsız Firestore sorguları | Uygulandı, KABUL EDİLDİ |
| ADR-004 | 2026-12-30 | Test için `authStateChangesProvider` + `ThemeNotifier(autoLoad: false)` kancası (constructor parametresi yerine Riverpod) | Neon | REVİZYONLU ONAY | `themeProvider` Firebase'siz testte `no-app` hatası veriyordu; Riverpod yaklaşımı #004'e hazırlık sağlar | Uygulandı, KABUL EDİLDİ |
| ADR-005 | 2026-12-30 | Auth-duyarlı provider yaşam döngüsü, `StateProvider<String?>` topluluk ID, saf `TodoItem` modeli (timestamp yazım noktasında) | Neon | REVİZYONLU ONAY | Oturumsuzken Firestore sorgusu/sızıntısı engellenir; model Firestore'dan bağımsız kalır; kullanıcı değişiminde state sıfırlanır | Uygulandı, KABUL EDİLDİ |
| ADR-006 | 2026-12-30 | #002b arka plan servisi oturum yaşam döngüsü: `authStateChanges` + `sessionEpoch` + abonelik iptali; `loadCommunityIds` `take(30)` sadeleştirmesi | Neon | REVİZYONLU ONAY (hibrit sıra: #002b → #005a) | Kullanıcı sonradan giriş yaptığında takip otomatik başlar; hesap değişiminde eski kullanıcı verisi sızmaz; >30 grupta `items` sorgusu gerçekten parçalanır | Uygulandı |
| ADR-007 | 2026-12-30 | #005a Faz-1 uyumlu (non-breaking) Firestore kuralları + Faz-2 (#005b) hedef sözleşmesi; 3 bileşik index, `firebase.json`, `docs/FIRESTORE_SCHEMA.md` | Neon | REVİZYONLU ONAY | Mevcut rastgele ID'li `community_members` ve `join_code` sorgusu nedeniyle katı kurallar bugün uygulamayı kırar; Faz-1 kritik açıkları kapatır, Faz-2 repository geçişiyle gelir | Uygulandı, kabul (mini düzeltme ile kapatıldı) |
| ADR-008 | 2026-12-30 | #005 kapanış düzeltmeleri: `isValidUserProfile` null alan kabulü + smoke 21. senaryo; `applyAuthUser` epoch'un await öncesi sabitlenmesi + `authSub` iptali | Neon | KOŞULLU KABUL sonrası zorunlu mini düzeltme | `profile_screen` `name: null` yazabildiği için kural deploy'da fotoğraf yüklemeyi kırardı; art arda auth geçişinde eski oturum listener'ı sızabilirdi | Uygulandı, push edildi |
| ADR-009 | 2026-12-30 | #005b-1 Repository katmanı (features + providers, services hariç), Riverpod `StreamProvider.autoDispose(.family)`, `userProvider` canlı akış + `photoBytes`, `_deleteCommunity` sırası (`items → community_members → communities`), `AuthScreen` `FirebaseException` | Neon | REVİZYONLU ONAY | UI/provider'lardan doğrudan Firestore erişimi kalkar; test edilebilirlik artar; topluluk silme yarıda kalırsa yetim belge riski azalır; `userProvider` tek canlı veri kaynağı olur | Uygulandı, KABUL EDİLDİ |
| ADR-010 | 2026-12-30 | #005b-2 Faz-2 katı kurallar: deterministik `community_members/{cid}_{uid}`, `join_codes/{code}`, `exists()` üyelik izolasyonu, atomik `WriteBatch` topluluk kurulumu, silme sırası `items → join_codes → members (kurucu sonda) → communities`, `migrate_faz2.py` backfill + cutover planı, `background_service` `whereIn <= 10` | Neon | REVİZYONLU ONAY | Faz-1'deki oturumlu geniş okuma ve `join_code` tarama açığı kapanır; veri göçü idempotent script ve emülatör testleriyle güvenceye alınır; cutover breaking olduğu için sırası dokümante edilir | Uygulandı, KABUL EDİLDİ |
| ADR-011 | 2026-12-30 | #005b-3 Profil fotoğrafı `photo_64` → Storage `profile_photos/{uid}/avatar.jpg` + `storage.rules` + `photoUrl` tek kaynak; lazy client migration (tek deneme guard, `photoUrl` varsa yalnızca temizleme); Firestore `users` yeni `photo_64` yazımı kapalı + `photoUrl` `^https?://` | Neon | REVİZYONLU ONAY | Firestore 1 MB limiti/Base64 şişkinliği biter; fotoğraf sahip-only Storage kurallarıyla korunur; legacy alan bozulmadan temizlenebilir; sabit yol token yenilemesi ve yetim dosya birikmemesi sağlar | Uygulandı, KABUL EDİLDİ |
| ADR-012 | 2026-12-30 | #006 Tarif → Liste köprüsü: inline seçmeli malzemeler (`_deselectedKeys` ile seçim korunur), Türkçe-duyarlı normalize + aktif (`isDone == false`) listede dedup, `TodoService.addMissingIngredients` (tek `getUser`, `{added, skipped, failed}`, ilk hatada kesme), manuel `addTodo` değişmedi | Neon | REVİZYONLU ONAY | Kullanıcı seçerek ekler, listede olanlar otomatik pasifleşir; eşzamanlı kullanıcı yarışında tam atomik dedup bilinçli feragat (best-effort istemci) | Uygulandı, KABUL EDİLDİ |
| ADR-013 | 2026-12-30 | #007 Etkileşimli Market BottomSheet: `MarketInfoSheet` (salt-okunur eksik Market ürünleri özeti + mesafe + koordinat kopyalama), `formatDistance` saf yardımcı, marker `onTap`, izin korumalı `myLocationEnabled`, `onMapCreated`/`dispose` yaşam döngüsü, `mapToolbarEnabled: true`; `url_launcher` ve hızlı tikleme ertelendi | Neon | REVİZYONLU ONAY | Haritasız/Firebase'siz test edilebilir sheet; konum izni yokken güvenli harita; paketsiz yol tarifi yaklaşımı bilinçli feragat | Uygulandı, KABUL EDİLDİ |
| ADR-014 | 2026-12-30 | #008a Şemasız liste UX: arama + kategori ChoiceChip + "Tamamlananları gizle" + onaylı toplu "Tamamlananları Temizle" (`TodoRepository.deleteItems` 400'lük batch, `TodoService.clearCompleted` yalnızca AsyncData/taze okuma), tekil toggle/delete hata SnackBar'ları, topluluk değişiminde filtre sıfırlama, kalan 2 analyze uyarısının temizliği | Neon | REVİZYONLU ONAY | Kullanıcı listeyi arayıp filtreleyebilir ve tamamlananları toplu temizleyebilir; tüm repoda analyze 0 sorun; #008b şema/rules değişikliği ayrı danışmaya bırakıldı | Uygulandı, KABUL EDİLDİ (3 mikro not kapatıldı) |

## Aktif Görevler

| ID | Öncelik | Görev | Durum | Neon Kararı |
| --- | --- | --- | --- | --- |
| #001 | P0 | Ajan sistemi dosyalarını oluştur, mevcut durumu ölç (`flutter analyze`, `flutter test`, auth/home rol özeti) | KABUL EDİLDİ | Teslim Neon tarafından kabul edildi |
| #002 | P0 | P0.1 `main.dart` seed ayrımı + P0.2 `background_service.dart` düzeltmesi | KABUL EDİLDİ | Koşullu onay + revizyonlar uygulandı; Neon kabul etti |
| #003 | P0 | Kırık testlerin yeşile dönmesi + `MarketApp` için Firebase-bağımsız test kancası | KABUL EDİLDİ | Revizyonlu onay: Riverpod `authStateChangesProvider` + `ThemeNotifier(autoLoad: false)` + 4 widget testi; Neon kabul etti |
| #004 | P1 | P1.1 Auth-duyarlı state (`themeProvider`, `userProvider`, `currentCommunityIdProvider`) + `FieldValue.serverTimestamp()` + `login_screen.dart` temizliği | KABUL EDİLDİ | Revizyonlu onay uygulandı: `String?` topluluk ID, `uid` tabanlı notifier'lar, saf `TodoItem`, `login_screen` silindi, 6 yeni test; Neon kabul etti |
| #002b | P1 | `background_service.dart` oturum yaşam döngüsü (`onStart` erken dönüş) + `loadCommunityIds` `take(30)` sadeleştirmesi | KABUL EDİLDİ | Neon: #005 hibrit planı kapsamında; kapanış düzeltmesi ve #004 teslimiyle kabul |
| #005a | P1 | Firestore Güvenlik ve Şema Sözleşmesi: koleksiyon/sorgu envanteri + `firestore.rules` + `firestore.indexes.json` + `firebase.json` + `docs/FIRESTORE_SCHEMA.md` + `tools/firestore_rules_smoke.py` | KABUL EDİLDİ | Neon: hibrit plan kapsamında #002b sonrası; emülatör smoke testi sonunda 21/21 |
| #005 | P1 | Karar maliyeti raporu (`docs/COST_REPORT.md`, 10 karar satırı) + push + `[TESLIM #005]` | KAPATILDI | Neon: 7 sütunlu tablo + borç özeti + #005b önerisi; teslim koşullu kabul, mini düzeltme tamamlandı |
| #005b-1 | P1 | Repository katmanı (`lib/repositories/`), provider'lar + ekranların Firestore'dan arındırılması, `userProvider` hizalaması, `_deleteCommunity` silme sırası, `AuthScreen` `FirebaseException` | KABUL EDİLDİ | Neon revizyonlu onay: `StreamProvider.autoDispose(.family)`, lazy Firestore, dokunulan dosyalarda 0 analyze sorunu |
| #005b-2 | P1 | Faz-2 şema & katı kurallar: `community_members/{communityId}_{uid}`, `join_codes/{code}` + backfill, `exists()` kuralları, geçici `!exists` dalının kaldırılması, `background_service` `whereIn <= 10` | KABUL EDİLDİ | Neon revizyonlu onay: atomik batch, join_code alanı, join_codes getAfter kuralları, 10 lookup sınırı, `migrate_faz2.py` (dry-run/apply/idempotent), emülatör testleri |
| #005b-3 | P1 | `photo_64` → Firebase Storage + `storage.rules` + `photoUrl` tekilleştirmesi + lazy migration + `users` yeni `photo_64` kilidi | KABUL EDİLDİ | Neon revizyonlu onay: sabit avatar yolu, create/update ayrı storage kuralları, lazy migration tetikleyicisi Firestore alanları, `photoUrl` http(s) doğrulaması, emülatör smoke |
| #006 | P2 | P2.1 Tarif → Liste köprüsü (seçmeli ekleme + deduplication) | KABUL EDİLDİ | Neon revizyonlu onay: inline CheckboxListTile, `_deselectedKeys`, Türkçe-duyarlı folding, aktif liste dedup, tek `getUser`, `{added, skipped, failed}` |
| #007 | P2 | P2.2 Etkileşimli market haritası: marker tap -> `MarketInfoSheet` (mesafe, koordinat kopyalama, eksik Market ürünleri özeti), izin/yaşam döngüsü korumaları | KABUL EDİLDİ | Neon revizyonlu onay: paketsiz yol tarifi, `distanceMeters` parametresi, normalize kategori filtresi, `myLocationEnabled` izin guard, `onMapCreated`/`dispose` düzeltmeleri, satır içi "Kopyalandı" |
| #008a | P2 | P2.3a Şemasız liste UX: arama, kategori filtresi, tamamlanan gizleme, onaylı toplu tamamlanan temizleme, tekil hata SnackBar'ları, topluluk değişiminde filtre sıfırlama, 2 analyze uyarısının temizliği | KABUL EDİLDİ | Neon revizyonlu onay: ChoiceChip + FilterChip, 400'lük batch, `clearCompleted` yalnızca AsyncData/taze okuma, oturumsuz StateError, `activity_logs` yazılmaz; mikro notlar (arama temizle ikonu, silinen kategori state'i, boş ID savunması) kapatıldı |
| #008b | P2 | P2.3b Şema + rules gerektiren liste UX: miktar/birim, fiyat/bütçe, sık alınanlar (ayrı danışma + migration planı) | Öneri | Bekliyor (ayrı `[DANISMA #012]`) |

## Danışma Geçmişi

| ID | Tür | Özet | Neon Yanıtı |
| --- | --- | --- | --- |
| #001 | DANIŞMA | Ajan sistemi kurulumu, protokol ve ilk yol haritası istendi | Neon kontrolcü rolünü devraldı: dosyalar (`AGENTS.md`, `.opencode/agents/...`, `docs/NEON_PROTOCOL.md`, `docs/DECISION_LOG.md`, `README.md`), ONAY/REVİZYON/RET protokolü ve P0–P3 yol haritası; #001 direktifi verildi |
| #001 | TESLİM | Ajan sistemi dosyaları oluşturuldu; analyze/test ölçümü ve auth/home özeti | KABUL EDİLDİ |
| #002 | DANIŞMA | P0.1 seed ayrımı + P0.2 background_service düzeltme planı | KOŞULLU ONAY: seed için `kDebugMode` + `SEED_FIRESTORE` çift kilit, idempotent deterministik OSM doc ID + 400'lük batch; arka planda önce cache'li mesafe sonra `items.limit(1)`, 50m distanceFilter, myUid null guard, whereIn 0/30 koruması, log dedupe, market bazlı 30 dk cooldown, int32 güvenli bildirim ID |
| #002 | TESLİM | P0.1 + P0.2 revizyonlarla uygulandı; dokunulan 3 Dart dosyasında analyze 0 sorun | KABUL EDİLDİ. Neon notları: (1) `loadCommunityIds` içindeki `take(30)` nedeniyle `hasMissingMarketItems` parçalama döngüsü ileride >30 grup için sadeleştirilmeli; (2) oturum yoksa `onStart` erken dönüyor, sonradan girişte servis başlamıyor — #004 sonrası servis yaşam döngüsü adımına not |
| #003 | DANIŞMA | Testlerin yeşile dönmesi + MarketApp Firebase-bağımsız test kancası | REVİZYONLU ONAY: constructor parametresi yerine `authStateChangesProvider` (StreamProvider<User?>) + `ThemeNotifier(autoLoad: false)`; `MarketApp` `.when(loading/error/data)`; 4 widget testi |
| #003 | TESLİM | #003 revizyonlarla uygulandı; analyze 0 hata, flutter test 4/4 yeşil | KABUL EDİLDİ |
| #004 | DANIŞMA | P1.1 auth-duyarlı state + serverTimestamp + login_screen temizliği planı | REVİZYONLU ONAY: `currentCommunityIdProvider` `String?` + `.select(uid)`; oturumsuzken `todoStreamProvider` boş liste; `ThemeNotifier(String? uid)` + `mounted` koruması; `UserNotifier(User?)` + `full_name` + `mounted`; `TodoItem` saf kalır, timestamp `TodoService.addTodo` içinde; `auth_screen` mounted + dispose; 6 Firebase'siz test |
| #004 | TESLİM | #004 revizyonlarla uygulandı; dokunulan dosyalarda analyze 0 sorun, flutter test 10/10 yeşil | KABUL EDİLDİ. Sıradaki iş önerisi: #005'i #005a (rules+indexes) ve #005b (repository) olarak ikiye bölmek; #002b mikro adımı kullanıcı onayına göre öne alınabilir; push kesinlikle kullanıcı onayına bağlı |
| #005 | DANIŞMA | Kullanıcının push onayı + sıradaki iş kararı + maliyet raporu talebi | REVİZYONLU ONAY: Push ONAY (işler bitince tek push); hibrit sıra #002b → #005a → docs/COST_REPORT.md; #005a için Faz-1 uyumlu kurallar + Faz-2 sözleşme, 3 index, firebase.json, docs/FIRESTORE_SCHEMA.md; maliyet raporu 7 sütun / 10 karar satırı |
| #005 | TESLİM | #002b + #005a + COST_REPORT tamamlandı; analyze 0 hata, test 10/10, emülatör rules 20/20; `neon-collab` push edildi | KOŞULLU KABUL: 2 bug — (1) `users` profil kuralı `name: null` reddediyor, (2) `applyAuthUser` epoch yarışı + `authSub` iptali. Kullanıcı devam onayı sonrası mini düzeltme commit'i |
| #005 | KAPANIŞ | Mini düzeltme: `isValidUserProfile` null alan kabulü + smoke 21. senaryo; `epoch = ++sessionEpoch` await öncesi + `authSub` cancel; analyze 0, test 10/10, smoke 21/21 | Kullanıcı onayıyla push edildi |
| #006 | DANIŞMA | #005b-1 repository katmanı, userProvider hizalaması, silme sırası, AuthScreen hata yönetimi planı | REVİZYONLU ONAY: features+providers kapsamı (services hariç), `StreamProvider.autoDispose(.family)`, `UserState` photo64/photoBytes, `deleteCommunity` 400'lük batch sırası + hata fırlatma, dokunulan dosyalarda 0 sorun, lazy Firestore, 5 model + fake repo testleri |
| #006 | TESLİM | #005b-1 uygulandı; touched dosyalarda analyze 0, flutter test 18/18 yeşil | KABUL EDİLDİ |
| #007 | DANIŞMA | #005b-2 Faz-2 şema/kurallar, backfill scripti ve `whereIn <= 10` planı | REVİZYONLU ONAY: `memberDocId` tek helper + `leaveCommunity` direct delete; atomik WriteBatch; `findCommunityByJoinCode` 6 hane regex + join_codes okuma; joinCommunity `join_code` alanı; delete sırası items→join_codes→members(kurucu sonda)→communities; join_codes `getAfter` kuralları; `isCommunityCreator` yalnızca communities/members okuma-silme; items/activity_logs tek `exists()`; `migrate_faz2.py` dry-run/apply, sayfalama, çakışma uyarısı, önce yaz sonra sil; 76 senaryo + migration/`runQuery` testleri |
| #007 | TESLİM | #005b-2 uygulandı; analyze 0 hata, test 19/19, rules smoke 76/76, migration smoke 46/46 | KABUL EDİLDİ |
| #008 | DANIŞMA | #005b-3 photo_64 -> Storage + storage.rules + photoUrl tekilleştirmesi + lazy migration planı | REVİZYONLU ONAY: sabit `profile_photos/{uid}/avatar.jpg`; `storage.rules` create/update+delete ayrı, sahip-only, 2 MB, jpeg/png/webp; Firestore users `photo_64` yeni yazımı kapalı, legacy silme/diğer alan güncellemeleri açık, `photoUrl` `^https?://`; lazy migration tetikleyicisi Firestore `profile.photoUrl`/`photo64`, tek deneme guard; `photoBytes` yalnızca legacy fallback; emülatör storage smoke |
| #008 | TESLİM | #005b-3 uygulandı; analyze 0 hata, test 23/23, firestore smoke 81/81, storage smoke 14/14, migration smoke 46/46 | KABUL EDİLDİ; kullanıcı onayıyla #005b-1/2/3 push edildi |
| #009 | DANIŞMA | #006 Tarif → Liste köprüsü planı (seçmeli checkbox, dedup, service sonucu, testler) | REVİZYONLU ONAY: inline CheckboxListTile + `_deselectedKeys`; eksikler seçili; yalnızca `isDone == false` aktif dedup; Türkçe-duyarlı normalize + boşluk sıkıştırma; `valueOrNull` yoksa `watchItems.first.timeout(5s)` ve hata fırlatma; manuel `addTodo` değişmez; tek `getUser`; `{added, skipped, failed}` ilk hatada kesme; testler + push onayı |
| #009 | TESLİM | #006 uygulandı; analyze 0 hata, test 38/38 yeşil, commit push edildi | KABUL EDİLDİ; 2 mikro not #007 commit'ine dahil edildi (`ValueKey(recipe.id)`, `hasListError` checkbox kilidi) |
| #010 | DANIŞMA | #007 Etkileşimli Market Haritası BottomSheet planı (sheet içeriği, paketsiz yol tarifi, yaşam döngüsü, testler) | REVİZYONLU ONAY: read-only özet, paketsiz kapsam (`mapToolbarEnabled` + koordinat kopyalama), `MarketInfoSheet` doğrudan `distanceMeters` alır, `IngredientMatcher.normalize` kategori filtresi, `myLocationEnabled` yalnızca izinle, `onMapCreated`/`dispose` düzeltmeleri, satır içi "Kopyalandı", `formatDistance` yuvarlama sonrası eşik, testler |
| #010 | TESLİM | #007 uygulandı; analyze 0 hata, test 47/47 yeşil | KABUL EDİLDİ; kullanıcı "devam" onayıyla 5e22790 push edildi |
| #011 | DANIŞMA | #008a şemasız liste UX + 2 uyarı temizliği planı | REVİZYONLU ONAY: yatay kategori ChoiceChip + "Tamamlananları gizle"; onaylı toplu temizleme (400'lük batch, activity_log yok, oturumsuz StateError); tekil toggle/delete hata SnackBar'ları; boş liste metni "Sağ üstten"; topluluk değişiminde filtre sıfırlama; görünmeyen kategori filtresinin düşmesi; `clearCompleted` yalnızca AsyncData/taze okuma; `#008b` ayrı danışma; push yok |
| #011 | TESLİM | #008a uygulandı; analyze 0 sorun (0 error / 0 warning / 0 info), test 68/68 yeşil | KABUL EDİLDİ; 3 mikro not aynı commit'e alındı (arama temizle yalnızca aramayı sıfırlar + test, silinen kategori state'i `ref.listen` ile temizlenir + test, `deleteItems` boş ID filtresi) |

## Firestore Bileşik Index Notları (#002)

`background_service.dart` içindeki sorgular için gereken bileşik index'ler (#005'te
`firestore.indexes.json` olarak resmiyete dökülecek):

| Koleksiyon | Alanlar | Kullanım |
| --- | --- | --- |
| `activity_logs` | `community_id` ASC, `timestamp` DESC | Kullanıcının gruplarındaki son hareketi dinleme (`whereIn` + `orderBy` + `limit(1)`) |
| `items` | `communityId` ASC, `category` ASC, `isDone` ASC | Market yakınındayken eksik Market ürünü kontrolü (`whereIn` + eşitlikler + `limit(1)`) |
| `items` | `communityId` ASC, `timestamp` DESC | `todoStreamProvider` liste akışı (`where` + `orderBy('timestamp', descending: true)`) — #005a'da eklenecek |

Index hazır değilse `activity_logs` listener'ı `onError` ile hatayı `debugPrint` eder;
konum sorgusu `try/catch` içinde loglanır (servis çökmez, sorgu sonucu boş sayılır).

## Ölçüm Notları

### 2026-12-30, bb0eb06 (başlangıç)

- `flutter analyze`: **41 sorun** — 1 hata (`test/widget_test.dart:16` `MyApp` sınıfı yok),
  2 uyarı ve info'lar (`avoid_print`, `use_build_context_synchronously`, deprecated
  `value`/`withOpacity`, kullanılmayan import/değişken).
- `flutter test`: **başarısız** — `test/widget_test.dart` derlenemiyor (`MyApp`).
- `AuthScreen` (`lib/features/auth/auth_screen.dart`) aktif ekran; `LoginScreen`
  (`login_screen.dart`) hiçbir yerde import edilmiyor (kullanılmayan eski ekran, otomatik
  kayıt davranışı içeriyor).
- `HomeScreen` kabuk: sekmeler `TodoListView` + `MapScreen`, drawer `CommunityDrawer`;
  `CommunityDrawer` profil, topluluk ayarları, tarifler ve çıkış navigasyonunu yönetiyor.

### 2026-12-30, #002 sonrası

- Dokunulan 3 Dart dosyası (`lib/main.dart`, `lib/services/seed_service.dart`,
  `lib/services/background_service.dart`): `flutter analyze` **0 sorun**.
- Genel `flutter analyze`: **30 sorun** — 1 hata hâlâ `test/widget_test.dart` (`MyApp`),
  kalanlar dokunulmayan dosyalardaki mevcut info/uyarılar.
- `flutter test`: hâlâ **başarısız** (`MyApp`); #003 kapsamında çözülecek.
- Gerçek Firestore / konum / bildirim davranışı bu ortamda çalıştırılamadı; yalnızca
  statik analiz yapıldı.
- Not: Seed çalıştırmak için: `flutter run --dart-define=SEED_FIRESTORE=true` (yalnızca
  debug derlemede etkili).

### 2026-12-30, #003 sonrası

- Dokunulan dosyalar (`lib/main.dart`, `lib/providers/auth_provider.dart`,
  `lib/providers/theme_provider.dart`, `test/widget_test.dart`): `flutter analyze`
  **0 sorun**.
- Genel `flutter analyze`: **28 sorun** — **0 hata**, 6 uyarı, 22 info (dokunulmayan
  dosyalardaki mevcut durum).
- `flutter test`: **4/4 yeşil** (oturumsuz AuthScreen, yükleniyor göstergesi, auth
  stream hatası, kayıt modu geçişi).
- Test kancası: `authStateChangesProvider.overrideWith(...)` ve
  `themeProvider.overrideWith((ref) => ThemeNotifier(autoLoad: false))`.

### 2026-12-30, #004 sonrası

- Dokunulan dosyalar (`lib/providers/todo_provider.dart`, `theme_provider.dart`,
  `user_provider.dart`, `lib/models/todo_item.dart`, `lib/features/auth/auth_screen.dart`,
  `test/widget_test.dart`, `test/providers_test.dart`): `flutter analyze` **0 sorun**.
- Genel `flutter analyze`: **25 sorun** — **0 hata**, 6 uyarı, 19 info (dokunulmayan
  dosyalardaki mevcut durum).
- `flutter test`: **10/10 yeşil** (4 widget + 6 provider/model testi).
- `lib/features/auth/login_screen.dart` silindi (hiçbir yerde kullanılmıyordu).
- `TodoItem.toMap()` artık `timestamp` içermez; sunucu zaman damgası
  `TodoService.addTodo` içinde `FieldValue.serverTimestamp()` ile eklenir.
- `user_provider.dart`: `full_name` alanı okunur, oturumsuzken sonsuz loading
  düzeltildi, `mounted` kontrolleri eklendi.

### 2026-12-30, #002b ve #005a sonrası

- `#002b` (`background_service.dart`): `flutter analyze` 0 sorun; `flutter test`
  10/10 yeşil. Oturum yaşam döngüsü `authStateChanges().distinct(uid)` +
  `sessionEpoch` + abonelik iptali ile yenilendi; `stopService` temiz kapanış;
  `loadCommunityIds` üzerindeki `take(30)` kaldırıldı, `activity_logs` listener'ı
  30 sınırını koruyor.
- `#005a`: `firestore.rules`, `firestore.indexes.json`, `firebase.json`,
  `docs/FIRESTORE_SCHEMA.md`, `tools/firestore_rules_smoke.py` eklendi.
  JSON dosyaları geçerli; Firestore Emulator smoke testi **20/20 geçti** (JDK 21).
  Kural deploy'u kullanıcıya aittir; `.firebaserc` yoktur.
- `#005` kapanış: `users` kuralında `name: null` (profil fotoğrafı akışı) kabul
  edilir; smoke testi **21/21**. `background_service.dart` epoch yarışı kapatıldı,
  `authSub` stopService'te iptal edilir. `flutter test` 10/10, analyze 0 sorun.

### 2026-12-30, #005b-1 sonrası

- `lib/repositories/` eklendi: `user_repository.dart`, `community_repository.dart`,
  `catalog_repository.dart`, `todo_repository.dart`, `theme_repository.dart`
  (lazy `FirebaseFirestore` erişimi, Riverpod provider'ları).
- `lib/models/` eklendi: `user_profile.dart`, `community.dart`,
  `community_member.dart`, `recipe.dart`, `market.dart`.
- `lib/features/**` ve `lib/providers/**` içinde doğrudan `FirebaseFirestore`,
  `cloud_firestore`, `QuerySnapshot`, `DocumentSnapshot` kullanımı kalmadı.
- `userProvider` artık `users/{uid}` için tek canlı veri kaynağı: `name`, `email`,
  `photoUrl`, `photo64`, `photoBytes` (decode `UserNotifier` içinde bir kez, bozuk
  Base64 çökertmez); `ProfileScreen` ve `CommunityDrawer` bunu kullanır.
- `CommunityRepository.deleteCommunity`: `items` → `community_members` →
  `communities` sırası, 400'lük batch'ler, son adım ayrı `delete()`; hata fırlatır,
  UI `try/catch` + SnackBar gösterir.
- Yeni testler: 5 model testi + `userProvider` canlı akış/bozuk Base64,
  `todoStreamProvider` fake repo, `themeProvider` fake repo. Toplam **18/18 yeşil**.
- `flutter analyze lib test`: **2 uyarı** (dokunulmayan `todo_list_view.dart` —
  `unused_local_variable`, `unused_element`); dokunulan dosyalarda **0 sorun**.
  İstenen ölçümde `todo_list_view.dart`'a dokunulmadı.
- `firestore.rules` bu adımda değiştirilmedi; geçici `!exists` dalı #005b-2'de
  kaldırılacak. `background_service.dart` ve `seed_service.dart` direct erişimleri
  kapsam dışı (background #005b-2, seed Admin SDK notu).

### 2026-12-30, #005b-2 sonrası

- `CommunityRepository`: `memberDocId` tek helper; `createCommunityWithAdmin` tek
  `WriteBatch` ile `communities` + `join_codes` + `community_members/{id}_{uid}`;
  `findCommunityByJoinCode` `^\d{6}$` doğrulamalı `join_codes/{code}` get;
  `isMember` ve `leaveCommunity` deterministik belge üzerinden; `joinCommunity`
  `join_code` alanıyla; `deleteCommunity` sırası `items → join_codes →
  community_members (kurucu en sonda) → communities`.
- `firestore.rules` Faz-2: `isMember` / `isCommunityCreator` / `isListAuthorized`;
  `join_codes` `getAfter` + `created_by`; `communities` üye/kurucu `get`, `list:false`;
  `community_members` deterministik ID + admin/join_code doğrulaması, `!exists` dalı
  kaldırıldı; `items` kişisel/üye izolasyonu; `activity_logs` yalnızca üye.
- `background_service.dart`: `_firestoreWhereInLimit = 10` (Faz-2 10 lookup sınırı).
- `tools/migrate_faz2.py`: dry-run varsayılan, `--apply`, `--prod` + yalnızca
  `FIRESTORE_ACCESS_TOKEN` env, `nextPageToken` sayfalama, admin öncelikli birleştirme,
  join_code/mevcut join_codes çakışma uyarıları, önce yaz sonra sil, deterministik ID'li
  belgeleri silmeme. `tools/migrate_faz2_smoke.py`: legacy → dry-run → apply →
  ikinci apply idempotent → Faz-2 erişim testi.
- Doğrulama: `flutter analyze` 0 hata (2 uyarı dokunulmayan `todo_list_view.dart`);
  `flutter test` **19/19**; `tools/firestore_rules_smoke.py` Faz-2 **76/76**;
  `tools/migrate_faz2_smoke.py` **46/46**.
- `docs/FIRESTORE_SCHEMA.md` ve `docs/COST_REPORT.md` güncellendi: Faz-2 kuralları,
  backfill/cutover sırası ve breaking cutover notu (yeni app Faz-1'de çalışmaz, eski app
  Faz-2'de kırılır → backfill dry-run/apply → rules/indexes deploy → yeni app yayını).
- Rules/indexes deploy EDİLMEDİ; prod backfill kullanıcıya ait; gerçek cihaz runtime
  doğrulaması yok. #005b-3 (Storage) sıradaki adım.

### 2026-12-30, #005b-3 sonrası

- `lib/repositories/profile_photo_repository.dart`: lazy `FirebaseStorage?`;
  `maxProfilePhotoBytes = 2 MB`; magic bytes MIME tespiti (`image/png`, `image/webp`,
  varsayılan `image/jpeg`); sabit yol `profile_photos/{uid}/avatar.jpg` `putData` →
  `getDownloadURL`.
- `storage.rules`: sahip-only read/create/update/delete; ≤2 MB; `image/(jpeg|png|webp)`;
  diğer tüm yollar red; create/update ile delete ayrı kurallar. `firebase.json`:
  `storage.rules` + `emulators.storage` `127.0.0.1:9199`.
- `UserRepository`: `savePhotoUrl` (`photoUrl` + `photo_64: FieldValue.delete()` +
  `last_updated`, null olmayan `email`/`name` merge) ve `clearLegacyPhoto64`.
- `UserNotifier`/`UserState`: `photo64` kaldırıldı; `photoBytes` yalnızca Firestore
  `photoUrl` boşken legacy fallback; lazy migration tek deneme bayrağı ve `mounted`
  kontrolüyle; `photoUrl` dolu + `photo_64` varsa yalnızca temizleme; `uploadProfilePhoto`
  hata fırlatır.
- `ProfileScreen`: `XFile.readAsBytes()` (`dart:io` kaldırıldı), 2 MB ön kontrolü,
  `imageQuality: 75`, `maxWidth: 800`; `ProfileScreen`/`CommunityDrawer` UI önceliği
  `NetworkImage(photoUrl)` → legacy `MemoryImage(photoBytes)`; `CircleAvatar`
  `onBackgroundImageError` yalnızca `backgroundImage != null` iken bağlı.
- `firestore.rules` users: create'te `photo_64` yasak; update'te legacy alan
  değişmeden durabilir veya silinebilir, yeni/değişen `photo_64` 403; `photoUrl`
  `^https?://` (veya boş) ve ≤2048. `isValidUserProfile` içinden `photo_64` çıkarıldı.
- `tools/storage_rules_smoke.py` eklendi; `tools/firestore_rules_smoke.py` users
  senaryoları güncellendi.
- Doğrulama: `flutter analyze` 0 hata (2 uyarı dokunulmayan `todo_list_view.dart`);
  `flutter test` **23/23**; firestore rules smoke **81/81**; storage rules smoke
  **14/14**; migration smoke **46/46**.
- `FIRESTORE_SCHEMA.md` (Storage bölümü, `firebase deploy --only storage`),
  `COST_REPORT.md` (§5), `DECISION_LOG.md` güncellendi. Deploy/push yapılmadı;
  gerçek cihaz/Storage runtime doğrulaması yok; pasif hesapların legacy `photo_64`
  alanı lazy migration kapsamı dışında kalır (doküman notu).

### 2026-12-30, #006 sonrası

- `lib/utils/ingredient_matcher.dart`: Türkçe-duyarlı `normalize` (trim + çoklu
  boşluk sıkıştırma + İ/I/ı/i ve combining dot → `i` + lowercase) ve
  `uniqueIngredients` (boşları at, normalize tekrarları çıkar, ilk orijinali koru).
- `lib/providers/todo_provider.dart`: `AddIngredientsResult {added, skipped, failed}`;
  `TodoService._resolveCurrentUser` (authStateChangesProvider değeri → güvenli
  FirebaseAuth fallback), `_resolveUserName` (döngüden önce bir kez), ortak
  `_writeTodoItem`; `addMissingIngredients` önce `todoStreamProvider.valueOrNull`,
  yoksa `watchItems(communityId).first.timeout(5 sn)`, hata/timeout'ta yazmadan
  fırlatır; yalnızca `isDone == false` aktif listede olmayanları ekler; ilk yazım
  hatasında kesip kalanları `failed` sayar; oturum yoksa `StateError`. Manuel
  `addTodo` davranışı korunur (sadece oturum yoksa artık `StateError`).
- `lib/features/recipes/recipes_screen.dart`: `_RecipeCard` (ConsumerStatefulWidget)
  inline `CheckboxListTile`; `_deselectedKeys` seçim state'i; aktif listedekiler
  "Listede var" + disabled; tamamlanmış ürünler seçilebilir; eksikler varsayılan
  seçili; "Tümünü seç / Temizle" (eksik ≥ 2); buton etiketleri `(N)`, `(0)` pasif,
  `"Tüm malzemeler listede"`, `"Liste bilgisi alınamadı"`; `todoStreamProvider`
  `AsyncError` uyarısı + kilit; `isAdding` progress/çift tık kilidi; `SnackBar`
  tam/kısmi hata/hata mesajları; tüm await sonrası `if (!mounted) return`.
- Testler: `test/ingredient_matcher_test.dart`, `test/todo_service_test.dart`,
  `test/recipes_screen_test.dart` eklendi. Toplam `flutter test` **38/38 yeşil**.
- `flutter analyze lib test`: **0 hata**, 2 uyarı (dokunulmayan `todo_list_view.dart`).
- `COST_REPORT.md` §6 (#006 karar satırı), `DECISION_LOG.md` (`#002b` ve
  `#005b-1/2/3` KABUL EDİLDİ, ADR-012, #009) güncellendi. Tek commit + push.

### 2026-12-30, #007 sonrası

- `lib/utils/distance_formatter.dart`: `formatDistance(double? meters)` —
  null/NaN/infinity/negatif → `'—'`; yuvarlama sonrası `<1000` → `'X m'`;
  `>=1000` → `'X,Y km'` (virgül).
- `lib/features/map/market_info_sheet.dart`: `MarketInfoSheet` (ConsumerStatefulWidget) —
  başlık, mesafe (`distanceMeters == null` → "Konum bilgisi yok"), koordinat satırı,
  "Kopyala" → satır içi "Kopyalandı" + check ikonu; eksik ürünler `todoStreamProvider`
  üzerinden `isDone == false` + `IngredientMatcher.normalize(category) == 'market'`;
  loading/error/boş/uzun liste (Flexible + SingleChildScrollView, maxHeight %70).
  `geolocator`/harita/platform kanalı bağımlılığı yok (kopyalama hariç, testte mock).
- `lib/features/map/map_screen.dart`: `_position`, `_hasLocationPermission`
  (`myLocationEnabled`/`myLocationButtonEnabled` yalnızca izinle), marker `onTap` →
  tıklama anında `Geolocator.distanceBetween` + `MarketInfoSheet`, `mapToolbarEnabled:
  true`, `onMapCreated` mounted guard + konum varsa kamerayı taşıma, `dispose()`
  `controller?.dispose()`, `_determinePosition` try/catch + mounted kontrolleri,
  yenile FAB `tooltip: 'Yenile'` → `_loadMarkets()` + `_determinePosition()` (konum
  yoksa sabit başlangıca geri atmaz).
- `#006` mikro notları: `_RecipeCard(key: ValueKey(recipes[index].id))`,
  `CheckboxListTile.onChanged` kilidine `hasListError` eklendi.
- `background_service.dart`: kanonik `'Market'` sorgusu yorumu (#007).
- Testler: `test/distance_formatter_test.dart` (10 senaryo) ve
  `test/market_info_sheet_test.dart` (başlık/mesafe/kopyalama mock'u, km/null,
  normalize kategori filtresi, boş/loading/error, 20 ürün taşma kontrolü) eklendi.
  Toplam `flutter test` **47/47 yeşil**.
- `flutter analyze lib test`: **0 hata**, 2 uyarı (dokunulmayan `todo_list_view.dart`).
- `COST_REPORT.md` §7 (#007 karar satırı), `DECISION_LOG.md` (`#006`/`#009` KABUL
  EDİLDİ, ADR-013, #010) güncellendi. Push için kullanıcı teyidi bekleniyor.

### 2026-12-30, #008a sonrası

- `lib/utils/todo_filter.dart`: `TodoFilter.extractCategories` (boşları at, normalize
  tekilleştir, ilk orijinali koru) ve `TodoFilter.filterTodos` (title/addedBy arama,
  normalize kategori, `hideCompleted`, sıra korunur).
- `lib/repositories/todo_repository.dart`: `deleteItems(List<String> ids)` — boş liste
  erken dönüş, `toSet()` tekilleştirme, 400'lük `WriteBatch` parçaları.
- `lib/providers/todo_provider.dart`: `TodoService.clearCompleted()` — oturum yoksa
  `StateError`; `todoStreamProvider` yalnızca `AsyncData<List<TodoItem>>` iken güncel
  kabul edilir, aksi halde `watchItems(communityId).first.timeout(5 sn)`; yalnızca
  `isDone && id.isNotEmpty` ID'ler silinir; `activity_logs` yazılmaz; hata yutulmaz.
- `lib/features/home/todo_list_view.dart` (ConsumerStatefulWidget): arama alanı +
  temizle ikonu; yatay kategori `ChoiceChip`'leri ("Tümü" + kategoriler); "Tamamlananları
  gizle" `FilterChip`; "Tamamlananları Temizle" onay dialogu + `_isClearing` kilidi +
  SnackBar (`0` için "Silinecek tamamlanan ürün bulunamadı."); boş filtre mesajı +
  "Filtreleri temizle"; boş liste "Liste boş. Sağ üstten ekle!"; topluluk değişiminde
  `ref.listen` ile arama/kategori/hideCompleted sıfırlama; seçili kategorinin son ürünü
  silinince `effectiveCategory=null`; tekil toggle/delete `try/catch` + mounted +
  SnackBar; kullanılmayan `todoService` ve `_getCategoryIcon` kaldırıldı.
- Testler: `test/todo_filter_test.dart`, `test/todo_service_test.dart` (clearCompleted
  senaryoları), `test/todo_list_view_test.dart` eklendi. Toplam `flutter test`
  **69/69 yeşil** (mikro not testleri dahil).
- Neon #011 kabul mikro notları: arama `X` ikonu yalnızca aramayı temizler
  (`_clearSearch`; kategori/gizleme korunur + test); `ref.listen(todoStreamProvider)`
  ile artık var olmayan `_selectedCategory` state'ten temizlenir (+ "kategori geri
  gelince otomatik filtreleme yok" testi); `TodoRepository.deleteItems` boş ID'leri
  filtreler.
- `flutter analyze` (tüm proje): **0 error / 0 warning / 0 info**.
- `COST_REPORT.md` §8 (#008a karar satırı), `DECISION_LOG.md` (kopya #007 satırı
  temizlendi; #007/#010 KABUL EDİLDİ; ADR-014; #008a/#008b; #011) güncellendi.
  Push için kullanıcı teyidi bekleniyor.

## #005a / #005b İçin Teknik Notlar (Neon, #004 sonrası)

- `todoStreamProvider` sorgusu (`items`: `communityId` + `orderBy('timestamp', descending: true)`)
  bileşik index gerektirir; `firestore.indexes.json` içine eklenmeli.
- `AuthScreen._submit` içindeki `users/{uid}.set(...)` `FirebaseException` fırlatabilir;
  şu an yalnızca `on FirebaseAuthException` yakalanıyor — #005b repository geçişinde ele alınmalı.
- `userProvider` şu an UI ekranlarında tüketilmiyor (`profile_screen.dart` /
  `community_drawer.dart`); #005b'de tek veri kaynağı olacak şekilde hizalanmalı.
