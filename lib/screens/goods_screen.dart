import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../format.dart';
import '../models/sku.dart';
import '../state/stock_controller.dart';
import 'goods_form_screen.dart';

class GoodsScreen extends StatelessWidget {
  const GoodsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final stock = context.watch<StockController>();
    if (stock.loading || !stock.ready) {
      return const Center(child: CircularProgressIndicator());
    }
    return Stack(
      children: [
        ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 88),
          children: [
            Text(
              'Bentuk dan ambang dipakai saat mode hemat. Jika sambungan diatur ke selalu tanya 9router, ambang hanya cadangan.',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 12),
            for (final sku in stock.skus)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(sku.name),
                subtitle: Text(
                  '${sku.shape.label} · ${sku.unit} · ambang ${formatThreshold(sku.threshold)}',
                ),
                onTap: () => _openForm(context, sku),
              ),
          ],
        ),
        Positioned(
          right: 16,
          bottom: 16,
          child: FloatingActionButton.extended(
            onPressed: () => _openForm(context, null),
            icon: const Icon(Icons.add),
            label: const Text('Barang'),
          ),
        ),
      ],
    );
  }
}

Future<void> _openForm(BuildContext context, Sku? sku) {
  return Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => GoodsFormScreen(existing: sku),
    ),
  );
}
