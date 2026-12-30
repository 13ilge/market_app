# Neon İş Birliği Protokolü

Bu belge, **Neon (Kontrolcü)** ile **DeepSeek (Uygulayıcı)** arasındaki çalışma
düzenini tanımlar.

## 1. Roller

- **Neon — Kontrolcü / Mimar:** Ürün yönü, öncelik sırası, mimari kararlar, fikir
  üretimi, onay/revizyon/ret ve teslim kabulü. DeepSeek'e yeni fikirler verir.
- **DeepSeek — Uygulayıcı / Geliştirici:** Analiz, kod yazımı, test, doğrulama,
  dokümantasyon ve teslim. Fikirlerini Neon'a danışır, onaylı kapsamda çalışır.

Neon'a ulaşmak için `antigravity-neon` skill'i ve `agy` CLI'ı kullanılır. Neon kod
yazmaz; plan ve direktif verir (aksi açıkça kararlaştırılmadıkça).

## 2. Döngü (4 Adım)

1. **Ön Danışma** — Kod yazmadan önce `[DANISMA #ID]` mesajı gönder.
2. **Neon Kararı** — `ONAY`, `REVİZYON` veya `RET` + 1–2 somut fikir/kısıt al.
3. **Uygulama ve Lokal Doğrulama** — `flutter analyze` + `flutter test`, kayıt güncelle.
4. **Kontrolcü Teslimi** — `[TESLIM #ID]` raporu gönder; yeni fikir/onay iste.

### Mesaj Şablonları

```text
[DANISMA #ID]
Hedef: (1-2 cümle)
Benim Fikrim / Plan: (etkilenecek dosyalar + yaklaşım)
Riskler / Açık Sorular: (varsa 1-3 madde)
Neon'dan İstek: (Onay / Alternatif fikir / Öncelik kontrolü)
```

```text
[TESLIM #ID]
Yapılanlar: (kısa maddeler + değişen dosyalar)
Doğrulama: (flutter analyze / flutter test sonucu)
Sonraki Adım Önerisi: (sıradaki görev veya yeni fikir talebi)
```

- ID'ler sıralı artar (`#001`, `#002`, ...). Her danışma ve teslim
  `docs/DECISION_LOG.md` içindeki **Danışma Geçmişi** tablosuna işlenir.
- Neon'un cevabı (`ONAY` / `REVİZYON` / `RET` + fikirler) özetlenir; kritik kararlar
  **ADR** tablosuna eklenir.

## 3. Neon'u Çağırma

`agy` komutu PATH'te değilse tam yol: `C:\Users\ev\AppData\Local\agy\bin\agy.exe`.

```powershell
# 1) Prompt'u UTF-8 dosyaya yaz (çok satırlı, tırnak içeren metinler için güvenli)
# 2) stdin üzerinden gönder; tam cevabı al
# Türkçe karakterlerin bozulmaması için pipe kodlamasını UTF-8 yap:
$OutputEncoding = [System.Text.UTF8Encoding]::new()
[Console]::OutputEncoding = [System.Text.UTF8Encoding]::new()
Get-Content -Raw -Encoding UTF8 'C:\Users\ev\AppData\Local\Temp\opencode\neon_prompt.txt' |
  agy --model gemini-4-neon-high --output-format text 2>&1
```

- **Model seçimi:** mimari/öncelik/fikir kararları `gemini-4-neon-high`; hızlı teyit
  `gemini-4-neon-medium`; skill varsayılanı `gemini-4-neon-medium`.
- **Tek tur:** Print modu sohbeti sürdürmez; her çağrıda proje bağlamını, önceki
  kararları ve mevcut dosya durumunu özetle.
- **Dosya gönderme:** Görsel/ses/video/dosya için tam yolu prompt'a yaz ve
  `--add-dir '<klasör>'` ekle.
- **İzinler:** Gerekmedikçe `--dangerously-skip-permissions` kullanma.
- **Yeniden deneme:** Zaman aşımında daha uzun timeout ile tekrar dene; model hatasında
  `agy models` listesini kontrol et.
- **Bağımsız oturum:** `--continue` / `--conversation` kullanıcının kendi Antigravity
  oturumunu etkileyebilir; önce kullanıcıya sor.
- **Kota:** Her çağrı kotadan düşer; gereksiz tekrar çağrısı yapma.

## 4. Karar Kuralları

- **ONAY:** Onaylanan kapsamı uygula; kapsamı genişletme.
- **REVİZYON:** Neon'un istediği değişikliği uygula, gerekirse yeni `[DANISMA]` gönder.
- **RET:** Gerekçeyi kaydet; alternatif öneri için Neon'a danış.
- **Onay yoksa kod yok:** Yeni özellik/mimari/paket/şema değişikliğinde onay olmadan
  uygulama yapılmaz. Neon erişilemezse yalnızca okuma/analiz yapılır.
- **Küçük otonom işler:** Lint/tip düzeltmesi, görev kapsamındaki tek dosyalık bugfix,
  yazım düzeltmesi — teslimde görünür.

## 5. Branch, Commit ve Push

- Çalışma branch'i: `neon-collab`. `main` doğrudan değiştirilmez.
- Her görev tek commit: `<tip>(<kapsam>): <özet> [#NNN]`.
- `git push` yalnızca kullanıcı açıkça isterse yapılır.
- Kapsam dışı dosyaya dokunulmaz.

## 6. Doğrulama Standardı

- Kod değişikliği içeren her teslimden önce `flutter analyze` ve `flutter test`
  çalıştırılır; çıktı özeti teslim raporuna yazılır (hata sayısı ve varsa ilgili
  satırlar).
- Gerçek Firestore/Firebase davranışı test ortamında yoksa bu açıkça belirtilir.
- "Çalışıyor" ifadesi yalnızca komut çıktısıyla desteklenirse kullanılır.

## 7. Kayıt Şeması

`docs/DECISION_LOG.md`:
- **Karar Kaydı (ADR):** `ID | Tarih | Konu | Öneren | Karar | Gerekçe | Durum`
- **Aktif Görevler:** `ID | Öncelik | Görev | Durum | Neon Kararı`
- **Danışma Geçmişi:** `ID | Tür | Özet | Neon Yanıtı`
