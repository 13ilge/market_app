/// Mesafe değerini (metre) kullanıcıya gösterilecek metne çevirir.
///
/// - `null`, `NaN`, `infinity`, negatif → `'—'`
/// - Yuvarlama sonrası 1000 altı → `'X m'`
/// - 1000 ve üzeri → `'X,Y km'` (virgül ondalık)
String formatDistance(double? meters) {
  if (meters == null || meters.isNaN || meters.isInfinite || meters < 0) {
    return '—';
  }
  final rounded = meters.round();
  if (rounded < 1000) {
    return '$rounded m';
  }
  final km = (rounded / 1000).toStringAsFixed(1).replaceAll('.', ',');
  return '$km km';
}
