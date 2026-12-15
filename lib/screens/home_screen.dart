import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../format.dart';
import '../models/enums.dart';
import '../models/sku.dart';
import '../state/router_controller.dart';
import '../state/stock_controller.dart';
import 'camera_count_screen.dart';
import 'router_settings_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final stock = context.watch<StockController>();
    if (stock.loading || !stock.ready) {
      return const Center(child: CircularProgressIndicator());
    }
    final location = stock.activeLocation;
    final recent = stock.recentSessions;
    final router = context.watch<RouterController>();
    final theme = Theme.of(context);

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      children: [
        _RouterBanner(router: router),
        const SizedBox(height: 12),
        Text('Lokasi hitung', style: theme.textTheme.labelLarge),
        const SizedBox(height: 4),
        DropdownButton<String>(
          value: location.id,
          isExpanded: true,
          items: [
            for (final item in stock.locations)
              DropdownMenuItem(
                value: item.id,
                child: Text('${item.name} · ${item.zone}'),
              ),
          ],
          onChanged: (id) {
            if (id != null) stock.setActiveLocation(id);
          },
        ),
        const SizedBox(height: 8),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Terhitung hari ini', style: theme.textTheme.bodyMedium),
                const SizedBox(height: 4),
                Text(
                  '${stock.todayTotal} ${stock.todayUnit}',
                  style: theme.textTheme.headlineSmall,
                ),
                Text(
                  '${stock.todaySessionCount} sesi',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Arahkan kamera, kunci satu foto, lalu koreksi angka sebelum disimpan.',
          style: theme.textTheme.bodySmall,
        ),
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            key: const Key('count-button'),
            onPressed:
                stock.skus.isEmpty ? null : () => _startCount(context, stock),
            icon: const Icon(Icons.photo_camera_outlined),
            label: const Text('Hitung barang'),
          ),
        ),
        const SizedBox(height: 24),
        Text('Sesi terbaru', style: theme.textTheme.titleMedium),
        const SizedBox(height: 8),
        if (recent.isEmpty)
          Text(
            'Belum ada sesi di lokasi ini. Hitung barang untuk memulai.',
            style: theme.textTheme.bodyMedium,
          )
        else
          for (final session in recent)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(session.skuName),
              subtitle: Text(
                '${session.correctedCount} ${session.unit} · ${session.path.label} · ${formatClock(session.createdAt)}',
              ),
            ),
      ],
    );
  }
}

Future<void> _startCount(BuildContext context, StockController stock) async {
  final choice = await showModalBottomSheet<_CountChoice>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (context) => _SkuSheet(skus: stock.skus),
  );
  if (choice == null || !context.mounted) return;
  final location = stock.activeLocation;
  await Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => CameraCountScreen(
        sku: choice.sku,
        location: location,
        mode: choice.mode,
      ),
    ),
  );
}

class _RouterBanner extends StatelessWidget {
  const _RouterBanner({required this.router});

  final RouterController router;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final settings = router.settings;
    final connected = settings.isConfigured;
    final title = router.loading
        ? 'Memeriksa sambungan 9router'
        : connected
            ? '9router tersambung'
            : '9router belum disambungkan';
    final body = router.loading
        ? 'Kunci API dibaca dari HP ini.'
        : connected
            ? '${settings.model} · ${settings.preferModel ? 'setiap foto' : 'hanya saat ragu'}'
            : 'Hitungan lokal saja biasanya kurang akurat. Sambungkan 9router untuk menghitung dari foto.';
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: theme.textTheme.titleMedium),
            const SizedBox(height: 4),
            Text(body),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const RouterSettingsScreen(),
                    ),
                  );
                },
                child: Text(connected ? 'Ubah sambungan' : 'Sambungkan'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CountChoice {
  const _CountChoice(this.sku, this.mode);

  final Sku sku;
  final CountMode mode;
}

class _SkuSheet extends StatefulWidget {
  const _SkuSheet({required this.skus});

  final List<Sku> skus;

  @override
  State<_SkuSheet> createState() => _SkuSheetState();
}

class _SkuSheetState extends State<_SkuSheet> {
  CountMode _mode = CountMode.scattered;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Pilih barang', style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            SegmentedButton<CountMode>(
              segments: const [
                ButtonSegment(
                    value: CountMode.scattered, label: Text('Ceceran')),
                ButtonSegment(value: CountMode.pile, label: Text('Tumpukan')),
              ],
              selected: {_mode},
              onSelectionChanged: (value) =>
                  setState(() => _mode = value.first),
            ),
            const SizedBox(height: 8),
            Text(
              _mode == CountMode.scattered
                  ? 'Barang terpisah. Jika 9router tersambung, foto dikirim sekali lalu bisa dikoreksi.'
                  : 'Yang terlihat di permukaan dikali jumlah lapis. Isi lapis di layar tinjau.',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 8),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final sku in widget.skus)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(sku.name),
                      subtitle: Text(
                          '${sku.shape.label} · ambang ${formatThreshold(sku.threshold)}'),
                      onTap: () =>
                          Navigator.pop(context, _CountChoice(sku, _mode)),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
