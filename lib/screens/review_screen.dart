import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../engine/count_pipeline.dart';
import '../models/count_session.dart';
import '../models/enums.dart';
import '../models/sku.dart';
import '../models/stock_location.dart';
import '../state/stock_controller.dart';
import '../widgets/blob_overlay.dart';

class ReviewScreen extends StatefulWidget {
  const ReviewScreen({
    super.key,
    required this.sku,
    required this.location,
    required this.mode,
    required this.result,
    required this.imagePath,
    required this.imageWidth,
    required this.imageHeight,
  });

  final Sku sku;
  final StockLocation location;
  final CountMode mode;
  final PipelineResult result;
  final String? imagePath;
  final int imageWidth;
  final int imageHeight;

  @override
  State<ReviewScreen> createState() => _ReviewScreenState();
}

class _ReviewScreenState extends State<ReviewScreen> {
  late int _layers;
  late int _corrected;
  final _note = TextEditingController();
  bool _saved = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _layers = 1;
    _corrected = widget.result.visibleCount;
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  int get _estimate => widget.result.visibleCount * _layers;

  void _setLayers(int value) {
    final next = value.clamp(1, 30);
    final previous = widget.result.visibleCount * _layers;
    setState(() {
      _layers = next;
      if (_corrected == previous) {
        _corrected = widget.result.visibleCount * next;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final result = widget.result;
    final aspect =
        widget.imageHeight == 0 ? 0.0 : widget.imageWidth / widget.imageHeight;
    final file = widget.imagePath == null ? null : File(widget.imagePath!);
    final hasImage = file != null && aspect > 0 && file.existsSync();

    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop && !_saved) {
          final path = widget.imagePath;
          if (path != null) unawaited(File(path).delete());
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(widget.sku.name),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 16),
              child: Center(child: Text(widget.mode.label)),
            ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            if (hasImage)
              SizedBox(
                height: 280,
                width: double.infinity,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Image.file(file, fit: BoxFit.contain),
                    if (result.showBoxes)
                      BlobOverlay(
                        boxes: result.local.boxes,
                        imageAspect: aspect,
                        color: theme.colorScheme.primary,
                      ),
                  ],
                ),
              )
            else
              const SizedBox(
                height: 120,
                child:
                    Center(child: Text('Cuplikan video. Foto tidak disimpan.')),
              ),
            const SizedBox(height: 12),
            Card(
              color: _bannerColor(theme.colorScheme, result),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_message(result), style: theme.textTheme.titleSmall),
                    const SizedBox(height: 4),
                    Text(
                      result.modelCalls == 0
                          ? '0 panggilan ke 9router'
                          : '1 permintaan ke 9router · gambar diperkecil',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                _Metric(value: '${result.local.count}', label: 'Lokal'),
                _Metric(
                  value: result.modelCalls > 0 ? '${result.visibleCount}' : '—',
                  label: '9router',
                ),
                if (widget.mode == CountMode.pile) ...[
                  _Metric(value: '$_layers', label: 'Lapis'),
                  _Metric(value: '$_estimate', label: 'Perkiraan'),
                ],
              ],
            ),
            if (widget.mode == CountMode.pile) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  const Text('Lapis'),
                  const Spacer(),
                  IconButton(
                    onPressed:
                        _layers <= 1 ? null : () => _setLayers(_layers - 1),
                    icon: const Icon(Icons.remove),
                  ),
                  Text('$_layers'),
                  IconButton(
                    onPressed: () => _setLayers(_layers + 1),
                    icon: const Icon(Icons.add),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 8),
            Row(
              children: [
                const Text('Koreksi'),
                const Spacer(),
                IconButton(
                  onPressed: _corrected <= 0
                      ? null
                      : () => setState(() => _corrected--),
                  icon: const Icon(Icons.remove),
                ),
                Text('$_corrected ${widget.sku.unit}'),
                IconButton(
                  onPressed: () => setState(() => _corrected++),
                  icon: const Icon(Icons.add),
                ),
              ],
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _note,
              decoration: const InputDecoration(
                labelText: 'Catatan',
                hintText: 'Opsional',
              ),
              textInputAction: TextInputAction.done,
            ),
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed:
                      _saving ? null : () => Navigator.pop(context, false),
                  child: const Text('Ulangi'),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: _saving ? null : _save,
                  child: const Text('Simpan'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final stock = context.read<StockController>();
    final navigator = Navigator.of(context);
    final session = CountSession(
      id: 'sesi-${DateTime.now().microsecondsSinceEpoch}',
      skuId: widget.sku.id,
      skuName: widget.sku.name,
      unit: widget.sku.unit,
      locationId: widget.location.id,
      locationName: widget.location.name,
      mode: widget.mode,
      visibleCount: widget.result.visibleCount,
      layers: widget.mode == CountMode.pile ? _layers : 1,
      correctedCount: _corrected,
      path: widget.result.path,
      modelCalls: widget.result.modelCalls,
      confidence: widget.result.local.confidence,
      imageHash: widget.result.hashHex,
      imagePath: widget.imagePath,
      note: _note.text.trim(),
      createdAt: DateTime.now(),
    );
    await stock.saveSession(session);
    if (!mounted) return;
    _saved = true;
    navigator.pop(true);
  }
}

class _Metric extends StatelessWidget {
  const _Metric({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(value, style: Theme.of(context).textTheme.titleLarge),
          Text(label, style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    );
  }
}

Color _bannerColor(ColorScheme scheme, PipelineResult result) {
  if (result.modelError != null) return scheme.errorContainer;
  if (result.modelCalls > 0) return scheme.primaryContainer;
  if (result.path == CountPath.cache) return scheme.secondaryContainer;
  return scheme.surfaceContainerHighest;
}

String _message(PipelineResult result) {
  final failure = result.modelError;
  if (failure != null) return failure;
  if (result.modelCalls > 0) {
    return '9router melihat ${result.visibleCount}. Perkiraan lokal ${result.local.count}. Koreksi bila perlu, lalu simpan.';
  }
  if (result.local.count == 0 && result.path == CountPath.review) {
    return 'Tidak ada barang terdeteksi. Ulangi, atau isi jumlah secara manual.';
  }
  switch (result.path) {
    case CountPath.local:
      return 'Lokal cukup yakin, 9router tidak dipanggil. Koreksi bila angka terasa kurang.';
    case CountPath.review:
      return 'Lokal kurang yakin. Koreksi jumlahnya, atau sambungkan 9router lalu ulangi.';
    case CountPath.cache:
      return 'Foto ini mirip hitungan 10 menit terakhir. Angka lama dipakai lagi.';
    case CountPath.model:
      return 'Frame ini perlu 9router. Sambungkan lewat ikon kunci, atau isi jumlah di sini.';
  }
}
