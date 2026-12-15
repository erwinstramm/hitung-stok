import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/enums.dart';
import '../models/sku.dart';
import '../state/stock_controller.dart';

class GoodsFormScreen extends StatefulWidget {
  const GoodsFormScreen({super.key, this.existing});

  final Sku? existing;

  @override
  State<GoodsFormScreen> createState() => _GoodsFormScreenState();
}

class _GoodsFormScreenState extends State<GoodsFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _unit;
  late SkuShape _shape;
  late double _threshold;
  String? _error;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _name = TextEditingController(text: existing?.name ?? '');
    _unit = TextEditingController(text: existing?.unit ?? 'pcs');
    _shape = existing?.shape ?? SkuShape.round;
    _threshold = existing?.threshold ?? 0.85;
  }

  @override
  void dispose() {
    _name.dispose();
    _unit.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final existing = widget.existing;
    return Scaffold(
      appBar:
          AppBar(title: Text(existing == null ? 'Barang baru' : 'Ubah barang')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            TextFormField(
              controller: _name,
              decoration: const InputDecoration(labelText: 'Nama'),
              textInputAction: TextInputAction.next,
              onChanged: (_) {
                if (_error != null) setState(() => _error = null);
              },
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Isi nama barang.';
                }
                return null;
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _unit,
              decoration: const InputDecoration(labelText: 'Satuan'),
              validator: (value) {
                if (value == null || value.trim().isEmpty) return 'Isi satuan.';
                return null;
              },
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<SkuShape>(
              value: _shape,
              decoration: const InputDecoration(labelText: 'Bentuk'),
              items: [
                for (final shape in SkuShape.values)
                  DropdownMenuItem(value: shape, child: Text(shape.label)),
              ],
              onChanged: (shape) {
                if (shape != null) setState(() => _shape = shape);
              },
            ),
            const SizedBox(height: 16),
            Text(
                'Ambang keyakinan ${_threshold.toStringAsFixed(2).replaceAll('.', ',')}'),
            Slider(
              value: _threshold,
              min: 0.5,
              max: 0.95,
              divisions: 9,
              label: _threshold.toStringAsFixed(2),
              onChanged: (value) => setState(() => _threshold = value),
            ),
            const SizedBox(height: 8),
            Text(
              'Di atas ambang ini, dan bila bentuknya cocok, hitungan lokal disimpan tanpa model.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ],
            const SizedBox(height: 20),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton(
                onPressed: _save,
                child: const Text('Simpan'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final existing = widget.existing;
    final sku = Sku(
      id: existing?.id ?? 'sku-${DateTime.now().microsecondsSinceEpoch}',
      name: _name.text.trim(),
      unit: _unit.text.trim(),
      shape: _shape,
      threshold: _threshold,
      minFraction: existing?.minFraction ?? 0.002,
      maxFraction:
          _shape == SkuShape.box ? 0.35 : (existing?.maxFraction ?? 0.18),
    );
    final stock = context.read<StockController>();
    final navigator = Navigator.of(context);
    await stock.upsertSku(sku);
    if (!mounted) return;
    navigator.pop();
  }
}
