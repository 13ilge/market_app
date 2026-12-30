/// Tarif malzemeleri ile liste ürünlerini eşleştirmek için saf yardımcılar.
class IngredientMatcher {
  const IngredientMatcher._();

  /// Eşleştirme anahtarı: baştaki/sondaki boşlukları atar, iç boşlukları
  /// tek boşluğa indirir, Türkçe İ/I/ı/i ve combining dot farklarını ortak `i`
  /// altında birleştirir, ardından küçük harfe çevirir.
  ///
  /// Kaydedilecek metin bu fonksiyondan geçirilmez; yalnızca karşılaştırma
  /// anahtarı üretir.
  static String normalize(String raw) {
    final collapsed = raw.trim().replaceAll(RegExp(r'\s+'), ' ');
    final folded = collapsed
        .replaceAll('İ', 'i')
        .replaceAll('I', 'i')
        .replaceAll('ı', 'i')
        .replaceAll('\u0307', '');
    return folded.toLowerCase();
  }

  /// Boş/whitespace girdileri atar, normalize anahtara göre tekilleştirir ve
  /// ilk görünen orijinal (trim edilmiş) metni korur.
  static List<String> uniqueIngredients(Iterable<String> rawIngredients) {
    final seen = <String>{};
    final result = <String>[];
    for (final raw in rawIngredients) {
      final trimmed = raw.trim();
      if (trimmed.isEmpty) continue;
      final key = normalize(trimmed);
      if (key.isEmpty) continue;
      if (seen.add(key)) {
        result.add(trimmed);
      }
    }
    return result;
  }
}
