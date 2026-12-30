# market_app

Alışveriş listesi, market haritası, topluluk ve tarifleri bir arada sunan Flutter
uygulaması.

## Özellikler (mevcut durum)

- **Kimlik doğrulama:** E-posta/şifre ile giriş ve kayıt (`AuthScreen`).
- **Alışveriş listesi:** Kategorili ürün ekleme, topluluk bazlı paylaşımlı liste
  (`TodoListView`, `todo_provider`).
- **Market haritası:** OpenStreetMap kaynaklı market konumları (`MapScreen`,
  `assets/markets.json`).
- **Topluluk:** Davet kodları, üye yönetimi, topluluk ayarları (`CommunityDrawer`,
  `CommunitySettingsScreen`).
- **Tarifler:** Tarif malzemelerini alışveriş listesine ekleme (`RecipesScreen`).
- **Profil:** Ad, e-posta ve profil fotoğrafı (Base64) (`ProfileScreen`).
- **Arka plan servisi:** Konum ve veri değişikliklerine göre bildirim
  (`background_service`, `notification_service`).
- **Tema:** Açık/koyu tema desteği (`theme_provider`).

## Teknoloji

- Flutter 3.44 / Dart 3.12 (SDK `^3.10.4`)
- Riverpod, Firebase (Core, Auth, Cloud Firestore, Storage)
- Google Maps, Geolocator, `flutter_background_service`,
  `flutter_local_notifications`, `image_picker`, `permission_handler`

## Kurulum

```bash
flutter pub get
flutter run
```

Firebase yapılandırması (`google-services.json` / `GoogleService-Info.plist`) ve
Google Maps API anahtarı kurulumu gereklidir. `flutter analyze` ve `flutter test`
komutlarıyla doğrulama yapılır.

### Başlangıç Verisi (Seed)

Firestore başlangıç verileri artık her açılışta yüklenmez. Yalnızca açıkça istenirse ve
debug derlemede çalışır:

```bash
flutter run --dart-define=SEED_FIRESTORE=true
```

Seed idempotenttir: `markets` koleksiyonu doluysa atlanır, market doküman ID'leri
OpenStreetMap `type`/`id` değerlerinden deterministik üretilir, yazımlar 400'erli
batch'lerle yapılır. Gerekli Firestore bileşik index'leri için
[`docs/DECISION_LOG.md`](docs/DECISION_LOG.md) içindeki nota bakın.

## Klasör Yapısı

```text
lib/
  main.dart                      # Giriş noktası, tema, auth yönlendirmesi
  features/
    auth/                        # AuthScreen (aktif), LoginScreen (kullanılmayan eski)
    home/                        # HomeScreen, drawer, topluluk ayarları, liste görünümü
    map/                         # Market haritası
    profile/                     # Profil
    recipes/                     # Tarifler
  models/                        # todo_item
  providers/                     # theme, todo, user (Riverpod)
  services/                      # background, notification
assets/markets.json              # Market verisi
test/                            # Widget testleri
docs/
  NEON_PROTOCOL.md               # Neon–DeepSeek çalışma protokolü
  DECISION_LOG.md                # ADR, görevler, danışma geçmişi
AGENTS.md                        # Ajan rolleri ve bağlayıcı kurallar
.opencode/agents/                # OpenCode ajan tanımları
```

## Branch Çalışma Modeli

- Geliştirme branch'i: **`neon-collab`** (`main` doğrudan değiştirilmez).
- Bu branch'te **Neon (Kontrolcü)** ve **DeepSeek (Uygulayıcı)** birlikte çalışır.
- Yeni özellik/mimari/paket/şema değişikliği öncesi DeepSeek fikrini Neon'a danışır
  (`[DANISMA #ID]`), `ONAY`/`REVİZYON`/`RET` alır, uygular ve `[TESLIM #ID]` ile
  raporlar. Ayrıntılar: [`docs/NEON_PROTOCOL.md`](docs/NEON_PROTOCOL.md).
- Her görev tek commit: `<tip>(<kapsam>): <özet> [#NNN]`.

## Ajan Sistemi

Bu depo OpenCode ajanlarıyla geliştirilir; tüm ajanlar için bağlayıcı kurallar
[`AGENTS.md`](AGENTS.md) dosyasındadır. DeepSeek uygulayıcı profili:
`.opencode/agents/deepseek-implementer.md`. Karar ve görev takibi:
[`docs/DECISION_LOG.md`](docs/DECISION_LOG.md).
