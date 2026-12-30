# AGENTS.md — market_app Ajan Sistemi

Bu depo **Neon (Kontrolcü / Mimar)** ile **DeepSeek (Uygulayıcı / Geliştirici)** arasındaki
iş birliğiyle geliştirilir. Bu dosya tüm ajanlar için bağlayıcıdır.

> Bu dosya OpenCode tarafından otomatik olarak okunur. Ayrıntılı danışma protokolü:
> [`docs/NEON_PROTOCOL.md`](docs/NEON_PROTOCOL.md). Kararlar ve aktif görevler:
> [`docs/DECISION_LOG.md`](docs/DECISION_LOG.md).

## Proje Bağlamı

- **Uygulama:** `market_app` — alışveriş listesi, market haritası, topluluk ve tarifler.
- **Stack:** Flutter 3.44 / Dart 3.12, Riverpod (`flutter_riverpod`), Firebase
  (Core, Auth, Cloud Firestore, Storage), Google Maps, Geolocator,
  `flutter_background_service`, `flutter_local_notifications`, `image_picker`.
- **Giriş noktası:** `lib/main.dart` → `MarketApp` → `AuthScreen` / `HomeScreen`.
- **Çalışma branch'i:** `neon-collab`.

## Roller ve Yetki Matrisi

| Yetki | Neon (Kontrolcü) | DeepSeek (Uygulayıcı) |
| --- | --- | --- |
| Ürün yönü, öncelik, yeni fikir üretimi | Ana karar verici | Öneri getirir |
| Mimari, Firestore şeması, yeni paket ekleme | Onaylar veya reddeder | Teklif eder, onaysız uygulamaz |
| Kod yazma, refactor, test, `flutter analyze` | İnceler ve kabul eder | Yürütür |
| Küçük lint / tip düzeltmesi, tek dosyalık bugfix | Teslimde görür | Otonom uygulayabilir |
| Commit mesajı ve kapsam kontrolü | Kapsamı denetler | Yalnızca onaylı görev kapsamında |

**Neon = Kontrolcü.** DeepSeek her büyük adım öncesi fikrini Neon'a danışır, Neon'dan onay
veya yeni fikir alır; onaylı kapsam dışına çıkmaz.

## Danışmadan Yapma

Aşağıdaki işler için önce Neon'a `[DANISMA #ID]` gönder ve **ONAY** bekle:

- Yeni özellik veya davranış değişikliği
- Mimari değişiklik, repository/katman ekleme, dosya taşıma
- Yeni paket ekleme veya sürüm yükseltme
- Firestore koleksiyon/alan/şema değişikliği, güvenlik kuralları
- Birden fazla dosyayı etkileyen refactor
- Branch, push veya commit geçmişini etkileyen işlemler

Onay gerektirmeyenler: görev kapsamındaki küçük lint/tip düzeltmesi, tek dosyalık
açık bugfix, dokümantasyon yazım düzeltmesi. Bunlar da teslim raporunda belirtilir.

**Neon'a erişilemezse:** onay gerektiren işi durdur, yalnızca okuma/analiz yap ve
durumu kullanıcıya bildir.

## Çalışma Döngüsü (4 Adım)

1. **Ön Danışma:** Kod yazmadan önce `[DANISMA #ID]` şablonuyla Neon'a gel.
2. **Neon Kararı:** `ONAY`, `REVİZYON` veya `RET` + 1–2 somut fikir/kısıt al.
3. **Uygulama ve Doğrulama:** Onaylanan kapsamı uygula; `flutter analyze` ve
   `flutter test` çalıştır; `docs/DECISION_LOG.md` kaydını güncelle.
4. **Kontrolcü Teslimi:** `[TESLIM #ID]` şablonuyla raporla ve sıradaki adımı öner.

Her döngü küçük, incelenebilir ve geri alınabilir olmalı; tek commit'te birden fazla
özellik karıştırılmaz.

## Neon'a Ulaşma

Neon, Antigravity CLI (`agy`) üzerinden `antigravity-neon` skill'i ile çağrılır.
Print modu tek turludur; her çağrı bağımsızdır ve tüm bağlamı içermelidir.

```powershell
# Uzun/karmaşık prompt'ları dosyaya yazıp stdin'den ver (PowerShell tırnak ve UTF-8 sorunlarını önler)
$OutputEncoding = [System.Text.UTF8Encoding]::new()
[Console]::OutputEncoding = [System.Text.UTF8Encoding]::new()
Get-Content -Raw -Encoding UTF8 'C:\Users\ev\AppData\Local\Temp\opencode\neon_prompt.txt' |
  agy --model gemini-4-neon-high --output-format text
```

- Mimari / öncelik / fikir kararları: `gemini-4-neon-high`
- Hızlı kontrol / teyit: `gemini-4-neon-medium`
- Gerekmedikçe `--dangerously-skip-permissions` kullanma.
- Neon'un cevabını kullanıcıya **alıntılayarak** aktar; Neon'un söylemediği şeyi ona atfetme.

## Kod Standartları

- `flutter analyze` hedefi sıfır hatadır; mevcut uyarılar zamanla temizlenir, dokunulan
  dosyada yeni uyarı bırakılmaz.
- Yeni kodda `print()` yerine `debugPrint()` / logger kullanılır.
- UI ekranlarından doğrudan `FirebaseFirestore.instance` çağrısı yerine repository
  katmanı hedeflenir (onaylı görev kapsamında taşınır).
- Tarih alanlarında istemci saati yerine `FieldValue.serverTimestamp()` kullanılır.
- Mevcut dosyalardaki bozuk Türkçe karakterler (mojibake) ayrı bir onaylı görevdir;
  ilgisiz dosyalarda düzeltme yapılmaz.

## Branch ve Commit Kuralları

- Çalışma branch'i: `neon-collab`.
- Her görev tek commit; commit mesajı: `<tip>(<kapsam>): <özet> [#NNN]`
  (ör. `fix(background): sorguları toplulukla sınırla [#002]`).
- `git push` yalnızca kullanıcı açıkça isterse yapılır.
- Kapsam dışı dosya değişikliği yapılmaz; gerekirse önce Neon'a sorulur.

## Kayıt ve Referanslar

- [`docs/NEON_PROTOCOL.md`](docs/NEON_PROTOCOL.md) — roller, mesaj şablonları, çağrı kuralları
- [`docs/DECISION_LOG.md`](docs/DECISION_LOG.md) — ADR kayıtları, aktif görevler, danışma geçmişi
- [`README.md`](README.md) — proje özeti, kurulum, klasör yapısı
