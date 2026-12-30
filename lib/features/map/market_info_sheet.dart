import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/market.dart';
import '../../providers/todo_provider.dart';
import '../../utils/distance_formatter.dart';
import '../../utils/ingredient_matcher.dart';

/// Haritada bir market işaretine tıklanınca açılan salt-okunur bilgi sayfası.
///
/// `distanceMeters` harita ekranında tıklama anında hesaplanıp geçirilir;
/// böylece bu widget `geolocator`/harita platform kanallarından bağımsız test
/// edilebilir.
class MarketInfoSheet extends ConsumerStatefulWidget {
  const MarketInfoSheet({
    super.key,
    required this.market,
    this.distanceMeters,
  });

  final Market market;
  final double? distanceMeters;

  @override
  ConsumerState<MarketInfoSheet> createState() => _MarketInfoSheetState();
}

class _MarketInfoSheetState extends ConsumerState<MarketInfoSheet> {
  bool _copied = false;

  String get _coordinatesText =>
      '${widget.market.lat.toStringAsFixed(5)}, '
      '${widget.market.lng.toStringAsFixed(5)}';

  Future<void> _copyCoordinates() async {
    await Clipboard.setData(ClipboardData(text: _coordinatesText));
    if (!mounted) return;
    setState(() => _copied = true);
  }

  @override
  Widget build(BuildContext context) {
    final todoAsync = ref.watch(todoStreamProvider);
    final distanceText = widget.distanceMeters == null
        ? 'Konum bilgisi yok'
        : formatDistance(widget.distanceMeters);

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.7,
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.market.name,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  const Icon(Icons.near_me_outlined),
                  const SizedBox(width: 8),
                  Text(distanceText),
                ],
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  const Icon(Icons.place_outlined),
                  const SizedBox(width: 8),
                  Expanded(child: Text(_coordinatesText)),
                  TextButton.icon(
                    onPressed: _copyCoordinates,
                    icon: Icon(_copied ? Icons.check : Icons.copy, size: 18),
                    label: Text(_copied ? 'Kopyalandı' : 'Kopyala'),
                  ),
                ],
              ),
              const Divider(),
              todoAsync.when(
                loading: () => const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Center(child: CircularProgressIndicator()),
                ),
                error: (error, stackTrace) => const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Text('Liste bilgisi alınamadı.'),
                ),
                data: (items) {
                  // background_service Firestore sorgusu kanonik 'Market'
                  // kullanır; burada kategori normalize edilerek eşleştirilir.
                  final missing = items
                      .where((item) =>
                          !item.isDone &&
                          IngredientMatcher.normalize(item.category) ==
                              'market')
                      .toList();

                  if (missing.isEmpty) {
                    return const Padding(
                      padding: EdgeInsets.symmetric(vertical: 12),
                      child: Text('Market kategorisinde eksik ürün yok.'),
                    );
                  }

                  return Flexible(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.only(top: 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Eksik Market Ürünleri (${missing.length})',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 4),
                          ...missing.map(
                            (item) => ListTile(
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              leading: const Icon(
                                Icons.shopping_basket_outlined,
                                size: 20,
                              ),
                              title: Text(item.title),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
