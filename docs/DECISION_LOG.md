# Karar Günlüğü ve Aktif Görevler

Bu dosya Neon (kontrolcü) — DeepSeek (uygulayıcı) iş birliğindeki kararları, aktif
görevleri ve danışma geçmişini tutar. Biçim: [`NEON_PROTOCOL.md`](NEON_PROTOCOL.md).

## Karar Kaydı (ADR)

| ID | Tarih | Konu | Öneren | Karar | Gerekçe | Durum |
| --- | --- | --- | --- | --- | --- | --- |
| ADR-001 | 2026-12-30 | Neon'un kontrolcü, DeepSeek'in uygulayıcı olduğu 4 adımlı ajan sistemi | Neon | Onay (Neon direktifi) | Kullanıcı talebi: bu branch'te Neon ile ortak geliştirme, Neon kontrolcü | Uygulandı |
| ADR-002 | 2026-12-30 | Çalışma branch'i `neon-collab` | DeepSeek | Neon'a bildirildi (#001) | HEAD detached durumdaydı; çalışmanın izlenebilir bir branch'te olması için açıldı | Aktif |

## Aktif Görevler

| ID | Öncelik | Görev | Durum | Neon Kararı |
| --- | --- | --- | --- | --- |
| #001 | P0 | Ajan sistemi dosyalarını oluştur, mevcut durumu ölç (`flutter analyze`, `flutter test`, auth/home rol özeti) | TESLİM EDİLDİ | Neon direktifi #001 |
| #002 | P0 | P0.1 `main.dart` seed ayrımı + P0.2 `background_service.dart` düzeltmesi | DANIŞMAYA HAZIR | Bekliyor |
| #003 | P0 | P0.3 Kırık test (`MyApp` → `MarketApp`) ve temel test/analiz yeşili | Öneri | Bekliyor |
| #004 | P1 | P1.1 Auth-duyarlı state + `FieldValue.serverTimestamp()` | Öneri | Bekliyor |
| #005 | P1 | P1.2 Repository katmanı + `firestore.rules` | Öneri | Bekliyor |
| #006 | P2 | P2.1 Tarif → Liste köprüsü (seçmeli ekleme + deduplication) | Öneri | Bekliyor |
| #007 | P2 | P2.2 Etkileşimli market haritası (BottomSheet) | Öneri | Bekliyor |
| #008 | P2 | P2.3 Gelişmiş liste UX (kategori, miktar, bütçe, sık alınanlar) | Öneri | Bekliyor |

## Danışma Geçmişi

| ID | Tür | Özet | Neon Yanıtı |
| --- | --- | --- | --- |
| #001 | DANIŞMA | Ajan sistemi kurulumu, protokol ve ilk yol haritası istendi | Neon kontrolcü rolünü devraldı: dosyalar (`AGENTS.md`, `.opencode/agents/...`, `docs/NEON_PROTOCOL.md`, `docs/DECISION_LOG.md`, `README.md`), ONAY/REVİZYON/RET protokolü ve P0–P3 yol haritası; hemen #001 görevi verildi |
| #001 | TESLİM | Ajan sistemi dosyaları oluşturuldu; analyze/test ölçümü ve auth/home özeti | (rapor gönderildi) |

## Ölçüm Notları (2026-12-30, bb0eb06)

- `flutter analyze`: **41 sorun** — 1 hata (`test/widget_test.dart:16` `MyApp` sınıfı yok),
  uyarılar (kullanılmayan import/değişken, `avoid_print`, `use_build_context_synchronously`,
  deprecated `value`/`withOpacity`).
- `flutter test`: **başarısız** — `test/widget_test.dart` derlenemiyor (`MyApp`).
- `AuthScreen` (`lib/features/auth/auth_screen.dart`) aktif ekran; `LoginScreen`
  (`login_screen.dart`) hiçbir yerde import edilmiyor (kullanılmayan eski ekran, otomatik
  kayıt davranışı içeriyor).
- `HomeScreen` kabuk: sekmeler `TodoListView` + `MapScreen`, drawer `CommunityDrawer`;
  `CommunityDrawer` profil, topluluk ayarları, tarifler ve çıkış navigasyonunu yönetiyor.
