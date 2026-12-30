# Mimari Tercihler ve Feragat Maliyeti Raporu (`#001`–`#005a`)

Bu rapor, Neon (kontrolcü) — DeepSeek (uygulayıcı) iş birliğinde `#001`–`#005a`
arasında alınan mimari ve ürün kararlarının maliyet muhasebesidir. Amaç yalnızca
"neyi yaptık" değil; **neyi kazanıp neyden feragat ettiğimizi** ve **diğer seçeneği
seçsek bu kod tabanında ne olacağını** görünür kılmaktır.

**Kısa özet:** Ağırlıklı tercih, mevcut uygulamayı kırmayan küçük ve geri alınabilir
adımlarla önce güvenlik/maliyet/lifecycle açıklarını kapatmak, büyük mimari göçü
(repository + Faz-2 deterministik şema) `#005b`'ye bırakmak oldu. Bedeli: Faz-1
kurallarında geçici olarak gevşek kalan okuma izolasyonu ve teknik borç.

## 1. Karar Maliyeti Tablosu

| Karar / Görev | Seçilen Yol | Kazancımız | Feragat Ettiğimiz (Maliyet / Risk) | Alternatif Seçenek | Alternatifi Seçsek Ne Olurdu? (Karşı-Olgusal) | Geri Dönüş Maliyeti |
| --- | --- | --- | --- | --- | --- | --- |
| **1. Branch & push stratejisi** (`#001`, `#005`) | `neon-collab` branch'i (detached HEAD'den açıldı), tüm işler orada commit'lendi ve kullanıcı onayıyla tek seferde push edildi; `main`'e dokunulmadı | Tüm işler izlenebilir/geri alınabilir tek geçmişte; `main` `bb0eb06`'da temiz kalır; worktree detached HEAD tuzağından çıkıldı; remote'ta paylaşılabilir branch | `main` bu iyileştirmeleri henüz almıyor; kullanıcı ileride merge/PR yapmalı; ikinci bir branch bakım maliyeti; push sonrası yeniden yazma (force-push) yasağı disiplini | Detached HEAD'de devam veya doğrudan `main`'e commit + push | Detached HEAD'de kalmak worktree silinince commit'lerin kaybolma riski ve `origin` ile senkron sorunu; `main`'e doğrudan push ise inceleme kapısını atlar, `origin/main` ile çakışma/force-push riski doğurur | **Düşük** — `git switch main` / branch silme; commit'ler korunur |
| **2. `#002` Seed ayrımı** (`main.dart` → `seed_service.dart`) | `kDebugMode && --dart-define=SEED_FIRESTORE=true` çift kilidi; markets boşsa atlamak için `limit(1)`; deterministik `osm_{type}_{id}` ID + `merge:true`; 400'lük batch; `createMissingTables` aynı dosyada | Her açılışta yıkıcı `delete-all` + yeniden yükleme bitti; 500'lük batch limiti riski kalktı; yarım kalan seed tekrarında kopya üretmez; açılış maliyeti sıfıra indi; metinler düzgün UTF-8 | Seed artık otomatik değil, açık bayrak ister; **#005a sonrası katalog `write:false` olduğu için istemci seed'i deploy sonrası çalışmaz** (Admin SDK/Console gerekir); JSON'daki tüm marketler hâlâ tek tek yüklenir | Otomatik açılış seed'i (mevcut davranış) veya Admin SDK/Cloud Function seed script'i | Otomatik seed her açılışta tüm `markets`'i silip yeniden yazar (maliyet + veri kaybı riski) ve 500 batch sınırına takılabilir; Admin SDK script daha temiz olurdu ama ek kurulum/yetki gerektirir ve P0 düzeltmesini geciktirirdi | **Orta** — `seed_service.dart` çağrısını geri açmak + `main.dart` değişikliği; deploy sonrası seed için Admin SDK'ya geçiş zorunlu |
| **3. `#002` Arka plan konum/sorgu tasarımı** (`background_service.dart`) | 10 dk TTL'li bellek içi market cache + `distanceFilter: 50` + **önce mesafe, sonra** `items.limit(1)`; `whereIn` kullanıcı gruplarıyla sınırlı; market bazlı 30 dk cooldown; int32 güvenli bildirim ID'si | Market yakınında değilken **0 Firestore okuması**; yakınken tüm `items`/`markets` yerine en fazla birkaç `limit(1)` sorgusu; pil tüketimi belirgin düşer; başka kullanıcıların listeleri okunmaz; bildirim spam'i biter | Market listesi en fazla 10 dk eski kalabilir; 50 m filtre + 100 m eşik GPS sıçramasında bazı geçişleri kaçırabilir; mantık cihaz üzerinde ve test edilebilirliği Firebase'siz sınırlı; `whereIn` 30 sınırı | Her konum güncellemesinde tam koleksiyon sorgusu (eski davranış) veya Cloud Functions + geofencing | Eski davranışta pil ve Firestore okuma maliyeti patlar, veri sızıntısı sürer; Cloud Functions geofencing ölçeklenir ama Blaze planı, sunucu kodu ve büyük yeniden yazım gerektirir — bu turda bütçeyi aşar | **Orta** — tek dosya (`background_service.dart`) yeniden yazımı |
| **4. `#002b` Servis yaşam döngüsü** (`onStart`) | `autoStart: true` korundu; `onStart` içinde `authStateChanges().distinct(uid)` + `sessionEpoch` + eski `activitySub`/`positionSub` iptali + `stopService` temiz kapanış; `loadCommunityIds`'ten `take(30)` kaldırıldı | Kullanıcı sonradan giriş yaparsa takip otomatik başlar; hesap değişiminde eski kullanıcı verisi/aboneliği sızmaz; >30 grupta `items` sorgusu gerçekten 30'luk parçalara bölünür; kapanışta kaynak sızıntısı yok | Oturum kapatılsa da `autoStart: true` nedeniyle Android foreground bildirimi görünmeye devam eder; arka plan isolate'inde `authStateChanges` desteği gerçek cihazda doğrulanmadı; `activity_logs` listener'ı hâlâ ilk 30 grubu dinler | `autoStart: false` + `MarketApp` giriş/çıkışına göre servisi başlat/durdur; ya da `onStart`'taki erken `return` (eski davranış) | Erken `return` kullanıcı uygulamayı açıp sonra giriş yaparsa takibin bir sonraki açılışa kadar hiç başlamaması demekti; `autoStart:false` + `MarketApp` entegrasyonu çıkışta bildirimi de temizlerdi ama `main.dart`/platform channel değişikliği ve widget testlerinde `MissingPluginException` riski getirirdi | **Düşük** — servis yaşam döngüsü tek dosyada; `autoStart` ayarı `initializeService` içinde |
| **5. `#003` Test kancası** (`authStateChangesProvider` + `ThemeNotifier(autoLoad:false)`) | Riverpod `StreamProvider<User?>`; `MarketApp` `.when(loading/error/data)`; `ThemeNotifier(autoLoad:false)`; 4 widget + 6 provider testi, hiçbiri Firebase istemez | Firebase başlatmadan gerçek UI davranışı test edilir (AuthScreen, loading, hata, mod geçişi); hızlı ve deterministik; aynı kanca `#004` auth refactor'una zemin oldu; `Center` siyah ekran yükleme hatası `Scaffold` ile düzeldi | Üretim kodunda test amaçlı `autoLoad` parametresi taşınıyor; Firebase Auth'un gerçek oturum/ağ davranışı ve Firestore güvenlik kuralları bu testlerle kapsanmaz; `MarketApp` artık `Ref` yaşam döngüsüne bağlı | Constructor injection (`MarketApp(authStateChanges: ...)`) veya tam Firebase Emulator entegrasyon testleri | Constructor injection tek başına yetmezdi: `themeProvider` kurulumda `FirebaseAuth.instance` okuduğu için test yine `no-app` ile düşerdi (ikinci bir kanca gerekirdi). Emulator testleri daha yüksek gerçeklik sağlar ama Firebase kurulumu, eklenti/platform bağımlılıkları ve yavaş CI getirir | **Düşük** — provider ve test dosyaları izole |
| **6. `#004` State ve model ayrımı** (`String?` topluluk ID + saf `TodoItem` + yazım noktasında `serverTimestamp`) | `currentCommunityIdProvider` `String?` + `.select(uid)`; `todoStreamProvider` null iken Firestore'a dokunmaz; `ThemeNotifier(String? uid)` ve `UserNotifier(User?)` `mounted` kontrollü; `TodoItem.toMap()` timestamp içermez, `TodoService.addTodo` `FieldValue.serverTimestamp()` ekler; `login_screen.dart` silindi | Oturumsuzken Firestore'a anlamsız `'personal'` sorgusu gitmez (#005a kurallarıyla `PERMISSION_DENIED` önlenir); çıkışta eski UID/tema sızıntısı olmaz; sunucu zaman damgası istemci saat kaymasına bağışıklık; model Firestore'dan bağımsız; `full_name` okuma ve oturumsuz loading bug'ları düzeldi; `login_screen`'in riskli otomatik kayıt kodu silindi | Auth çözülene kadar liste kısa süre boş görünür; zaman damgasını artık her yazıcının eklemesi gerekir (yeni bir yazıcı unutursa sıralama bozulur); 3 provider'da ek karmaşıklık; gerçek giriş/çıkış davranışı cihazda test edilmedi | `'personal'` sentinel'i korumak + `TodoItem` içinde `DateTime.now()` (eski davranış) | Sentinel, oturumsuzken Firestore'a `'personal'` sorgusu atıp #005a kurallarında hataya/sızıntıya yol açardı. Model içi `DateTime.now()` istemci saatine güvenir ve domain modelini Firestore'a bağlardı (`#005b` repository geçişini zorlaştırırdı) | **Orta** — model + 3 provider + test imzaları |
| **7. `#005` İş sırası** (Hibrit `#002b` → `#005a` → `#005b`) | Önce küçük yaşam döngüsü kapanışı (`#002b`), sonra güvenlik kuralları + index + şema sözleşmesi (`#005a`), repository göçü (`#005b`) sonraya bırakıldı; her adım ayrı commit | Arka plan dosyası kapanıp sorgu envanteri netleştikten sonra kurallar/index'ler birebir uyumlu yazıldı; kritik güvenlik açıkları feature işinden önce kapatıldı; her commit tek başına incelenebilir/geri alınabilir | Repository refactor'u (UI'dan doğrudan Firestore'un çıkması) ertelendi; Faz-1 kurallar geçici olarak gevşek; kullanıcıya sunulacak yeni ürün özelliği (#006) bu turda yapılmadı; 3 iş aynı turda yapıldığı için inceleme yükü arttı | Doğrudan `#005b` repository katmanına giriş veya önce ürün özelliği (`#006` Tarif → Liste) | Repository'yi şema sözleşmesi olmadan yazmak eski rastgele ID / gevşek model üzerine kod yazıp `#005a`'da yeniden düzeltmeyi gerektirirdi. Önce `#006` ise güvenlik açıkları ve index'siz sorgularla yeni özellik yayınlamak demekti | **Düşük** — commit'ler bağımsız, sıra değişikliği geçmişi bozmaz |
| **8. `#005a` Güvenlik yaklaşımı** (Faz-1 uyumlu kurallar vs hemen Faz-2 katı kurallar) | **Faz-1 non-breaking:** varsayılan red, kullanıcı izolasyonu, katalog salt okunur, kendini admin ekleme engeli, sahte log engeli, `items.communityId` taşıma engeli; grup üyeliği bazlı okuma/silme izolasyonu `#005b`'ye bırakıldı | Kurallar bugün deploy edilebilir; mevcut UI (rastgele `community_members` ID'leri, `join_code` sorgusu, `_deleteCommunity` silme sırası) kırılmaz; en kritik açıklar (kullanıcı listesi, katalog tahrifi, sahte bildirim, kendini admin yapma) kapandı; geri dönüş tek dosya | Oturumlu herhangi bir kullanıcı hâlâ tüm `items`, `activity_logs`, `community_members` ve `communities` kayıtlarını okuyabilir; `join_code` taranabilir; `_deleteCommunity` için geçici `!exists` kural dalı; silme yetkileri gevşek | Hemen Faz-2 katı kurallar (`community_members/{communityId}_{uid}` + `exists()` + `join_codes/{code}`) | Faz-2 bugün deploy edilseydi `community_drawer.dart` rastgele ID ile üyelik yazdığı için grup oluşturma/katılma, `_deleteCommunity` sırası ve `join_code` sorgusu `PERMISSION_DENIED` verirdi; önce `#005b` şema göçünü zorunlu kılar, güvenlik deploy'u belirsiz süre ertelenirdi | **Düşük** — kural dosyası sürümü Console/CLI ile geri alınabilir; veri göçü gerektirmez |
| **9. `#005a` Katalog yazım kilidi & `join_code` tavizi** | `markets`/`categories`/`recipes`/`app_settings` istemci `write:false`; `communities` oturumlu kullanıcıya açık okuma (katılma akışı için); `feedbacks`/`usage_stats` tamamen kapalı | Katalog verisi istemciden tahrif edilemez (fiyat/market/tarif güvenilirliği); kullanılmayan koleksiyonlar saldırı yüzeyi olmaktan çıktı; mevcut davet koduyla katılma akışı çalışmaya devam eder | İstemci seed'i (`SEED_FIRESTORE`) deploy sonrası `PERMISSION_DENIED` alır → seed için Admin SDK/Console gerekir; `communities` listesi ve `join_code` oturumluya açık kaldığı için grup adları/kodları okunabilir (Faz-2'de `join_codes/{code}` ile çözülecek) | Katalog yazımını açık bırakmak veya `join_codes/{code}` göçünü şimdi yapmak | Yazım açık kalsaydı herhangi bir oturumlu kullanıcı `markets`/`recipes`/`categories` belgelerini değiştirebilirdi. `join_codes` göçünü şimdi yapmak `community_drawer` oluştur/katıl ekranlarını, mevcut verilerin backfill'ini ve `#005b` repository işini aynı tura sıkıştırırdı | **Orta** — `join_codes` göçü veri backfill + UI değişikliği gerektirir; katalog kilidi tek satır geri alınır |
| **10. `#005a` Rules doğrulama kapsamı** | Mevcut Firebase CLI 15.30.2 + önbellekteki Firestore Emulator (JDK 21) + `tools/firestore_rules_smoke.py`; 20 REST senaryosu, sahte JWT'lerle gerçek kural değerlendirmesi | 20/20 senaryo emülatörde kanıtlandı (anonim red, kullanıcı izolasyonu, list kapalı, katalog salt okunur, admin escalation engeli, `communityId` taşıma engeli, sahte log engeli, denetim silme engeli); ek npm paketi kurulmadı; betik tekrar çalıştırılabilir | JDK 21 + emülatör ortamı gerektirir (varsayılan Java 19 başarısız); yalnızca REST kural testi — Flutter istemcisinin gerçek uçtan uca akışı, index'lerin canlı sorgu performansı ve deploy sonrası ortam doğrulanmadı; bakımı gereken ek bir betik | Yalnızca statik inceleme veya `@firebase/rules-unit-testing` ile Node/CI testi | Statik inceleme, `get()/exists()` yol hataları veya koşul kısa devre davranışı gibi runtime kural hatalarını kaçırıp deploy sürprizi üretebilirdi; Node rules-unit-testing CI entegrasyonu daha standarttır ama yeni npm bağımlılığı + kurulum süresi isterdi | **Düşük** — betik bağımsız; emülatör kurulumu yoksa statik incelemeye düşülür |

## 2. Açık Kalan Teknik Borç ve Bilinçli Ertelenen Riskler

1. **Faz-2 grup izolasyonu yok:** `#005a` kurallarında oturumlu herhangi bir kullanıcı
   tüm `items`, `activity_logs`, `community_members`, `communities` kayıtlarını
   okuyabilir. Üyelik tabanlı `exists()` kuralları `#005b`'de deterministik
   `community_members/{communityId}_{uid}` ID'leriyle gelecek.
2. **`join_code` ve topluluk listesi açığı:** `community_drawer` `communities.where('join_code', ...)`
   sorgusu çalışabilsin diye `communities` oturumlu listeye açık. Hedef:
   `join_codes/{code}` koleksiyonu (`get` serbest, `list` kapalı) + `communities`
   okumasının üyelere daraltılması.
3. **`_deleteCommunity` silme sırası:** Topluluk önce siliniyor; `community_members`
   silinebilsin diye kurallarda geçici `!exists(communities/...)` dalı var
   (`TODO(#005b)`). Hedef sıra: `items` → `community_members` → `communities`.
4. **Rules `whereIn` / `get()` limiti:** Faz-2'de üyelik `exists()` kontrolleri
   devreye girince tek istekte en fazla 10 `exists()/get()` çağrısı olacağından
   `background_service.dart` parça boyutu 30'dan ≤10'a çekilmeli.
5. **Sunucu tarafı seed ihtiyacı:** `#005a` katalog `write:false` kuralı deploy
   edildikten sonra istemci seed'i çalışmaz; seed Admin SDK/Console'dan yapılmalı
   (veya geçici bakım kuralıyla).
6. **Profil fotoğrafı Firestore'da Base64 (`photo_64`):** 750 000 karakter sınırı
   eklendi ama maliyet/limit borcu sürüyor; Firebase Storage + `photoUrl`'e taşınmalı.
7. **`user_provider` tüketilmiyor ve alan adları tutarsız:** `full_name`/`name`,
   `photo_64`/`photoUrl`; `AuthScreen._submit` yalnızca `FirebaseAuthException`
   yakalıyor, `users.set` kaynaklı `FirebaseException` `#005b`'de ele alınmalı.
8. **Runtime doğrulaması eksik:** Gerçek cihazda Firebase Auth arka plan isolate
   davranışı, konum izinleri, bildirimler, Firestore kurallarının deploy sonrası
   canlı davranışı ve `--dart-define=SEED_FIRESTORE` akışı çalıştırılmadı.
   Kurallar için emülatör REST testi (20/20) yapıldı; Dart tarafı `flutter analyze`
   ve birim/widget testleriyle sınırlı.
9. **Kurallar henüz deploy edilmedi:** `firebase.json` hazır, `.firebaserc` yok;
   deploy kullanıcı tarafından `firebase deploy --only firestore:rules,firestore:indexes`
   ile yapılmalı.
10. **Analiz borcu:** Dokunulmayan dosyalarda 6 uyarı + 19 info (toplam 25) duruyor;
    eski dosyalardaki Türkçe mojibake karakterler ayrı bir onaylı göreve bırakıldı.
11. **`#002b` yaşam döngüsü tavizi:** Oturum kapatılsa da `autoStart:true` nedeniyle
    foreground bildirimi görünmeye devam eder; arka plan `activity_logs` listener'ı
    ilk 30 grubu dinler.

## 3. Sıradaki Önerilen Adım (`#005b`)

**Repository katmanı + Faz-2 şema/kural geçişi** — Neon'un `#005` kararındaki sıra:

1. `community_members/{communityId}_{uid}` deterministik ID'lerine geçiş ve
   `join_codes/{code}` koleksiyonu (veri backfill dahil).
2. `_deleteCommunity` silme sırasının `items` → `community_members` → `communities`
   olarak düzeltilmesi ve geçici kural dalının kaldırılması.
3. `exists()` tabanlı üyelik kuralları + `background_service` `whereIn` ≤10 uyumu.
4. UI ekranlarındaki doğrudan `FirebaseFirestore.instance` çağrılarının
   `lib/repositories/` altına taşınması; `AuthScreen` `FirebaseException` yönetimi;
   `userProvider`'ın `profile_screen`/`community_drawer` ile hizalanması.
5. `photo_64` → Firebase Storage göçü.

> Bu adım büyük ve veri göçü içerdiği için `#005b` ayrı bir danışma
> (`[DANISMA #006]`) ve Neon onayı ile başlatılmalıdır.
