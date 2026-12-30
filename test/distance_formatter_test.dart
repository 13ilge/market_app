import 'package:flutter_test/flutter_test.dart';
import 'package:market_app/utils/distance_formatter.dart';

void main() {
  group('formatDistance', () {
    test('geçersiz değerler tire döner', () {
      expect(formatDistance(null), '—');
      expect(formatDistance(-1), '—');
      expect(formatDistance(double.nan), '—');
      expect(formatDistance(double.infinity), '—');
    });

    test('1000 altı metre olarak yuvarlanır', () {
      expect(formatDistance(0), '0 m');
      expect(formatDistance(420), '420 m');
      expect(formatDistance(999.4), '999 m');
    });

    test('yuvarlama sonrası 1000 eşiği km gösterimine geçer', () {
      expect(formatDistance(999.6), '1,0 km');
      expect(formatDistance(1000), '1,0 km');
      expect(formatDistance(1550), '1,6 km');
    });
  });
}
