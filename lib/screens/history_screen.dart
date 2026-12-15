import 'dart:io';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../format.dart';
import '../models/count_session.dart';
import '../state/stock_controller.dart';

class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final stock = context.watch<StockController>();
    if (stock.loading || !stock.ready) {
      return const Center(child: CircularProgressIndicator());
    }
    final sessions = stock.sessions;
    if (sessions.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text('Belum ada sesi. Hitung barang dari tab Hitung.'),
        ),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
      itemCount: sessions.length,
      separatorBuilder: (context, index) => const Divider(height: 1),
      itemBuilder: (context, index) {
        final session = sessions[index];
        return ListTile(
          title: Text(session.skuName),
          subtitle: Text(
            '${session.locationName} · ${session.mode.label} · ${formatClock(session.createdAt)}',
          ),
          trailing: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${session.correctedCount}',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              Text(session.path.label),
            ],
          ),
          onTap: () => _showDetail(context, session),
        );
      },
    );
  }
}

void _showDetail(BuildContext context, CountSession session) {
  final path = session.imagePath;
  final file = path == null ? null : File(path);
  final hasImage = file != null && file.existsSync();
  showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (context) {
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(session.skuName,
                  style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 8),
              if (hasImage)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.file(file,
                        height: 180, width: double.infinity, fit: BoxFit.cover),
                  ),
                ),
              Text('${session.locationName} · ${session.mode.label}'),
              Text(
                  'Terlihat ${session.visibleCount} · lapis ${session.layers}'),
              Text(
                  'Tersimpan ${session.correctedCount} ${session.unit} · ${session.path.label}'),
              Text(session.modelCalls == 0
                  ? '0 panggilan model'
                  : '1 permintaan model'),
              if (session.note.isNotEmpty) Text(session.note),
            ],
          ),
        ),
      );
    },
  );
}
