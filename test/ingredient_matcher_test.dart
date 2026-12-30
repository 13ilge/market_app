import 'package:flutter_test/flutter_test.dart';
import 'package:market_app/utils/ingredient_matcher.dart';

void main() {
  group('IngredientMatcher.normalize', () {
    test('boşlukları sıkıştırır, baş/son boşluğu atar', () {
      expect(IngredientMatcher.normalize('  taze   domates  '), 'taze domates');
    });

    test('Türkçe İ/I/ı/i ve combining dot farklarını ortak i yapar', () {
      final variants = [
        'İRMİK',
        'IRMIK',
        'ırmık',
        'irmik',
        'i\u0307rmik',
      ];
      for (final variant in variants) {
        expect(IngredientMatcher.normalize(variant), 'irmik',
            reason: 'varyant: $variant');
      }
      expect(IngredientMatcher.normalize('IŞIK'), 'işik');
      expect(IngredientMatcher.normalize('ışık'), 'işik');
      expect(IngredientMatcher.normalize('SÜT'), 'süt');
    });
  });

  group('IngredientMatcher.uniqueIngredients', () {
    test('boşları atar, normalize tekrarları çıkarır, ilk orijinali korur', () {
      final result = IngredientMatcher.uniqueIngredients([
        ' Domates ',
        'domates',
        'İRMİK',
        'irmik',
        '   ',
        'Yumurta',
        'YUMURTA',
      ]);
      expect(result, ['Domates', 'İRMİK', 'Yumurta']);
    });

    test('boş/whitespace-only girdilerde boş liste döner', () {
      expect(IngredientMatcher.uniqueIngredients(['', '  ', '\t']), isEmpty);
    });
  });
}
