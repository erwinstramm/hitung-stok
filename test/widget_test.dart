import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hitung_stok/data/router_settings_store.dart';
import 'package:hitung_stok/data/stock_repository.dart';
import 'package:hitung_stok/screens/shell_screen.dart';
import 'package:hitung_stok/state/router_controller.dart';
import 'package:hitung_stok/state/stock_controller.dart';
import 'package:provider/provider.dart';

void main() {
  testWidgets('beranda menampilkan lokasi dan pilihan barang', (tester) async {
    final controller =
        StockController(MemoryStockRepository(StockSnapshot.seed()));
    final router = RouterController(MemoryRouterSettingsStore());
    await controller.init();
    await router.init();

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: controller),
          ChangeNotifierProvider.value(value: router),
        ],
        child: const MaterialApp(home: ShellScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Hitung barang'), findsOneWidget);
    expect(find.text('0 pcs'), findsOneWidget);
    expect(find.textContaining('Gudang A'), findsOneWidget);

    await tester.tap(find.text('Hitung barang'));
    await tester.pumpAndSettle();

    expect(find.text('Botol 600 ml'), findsOneWidget);
    expect(find.text('Ceceran'), findsWidgets);
    expect(find.text('Tumpukan'), findsOneWidget);
  });
}
