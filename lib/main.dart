import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'data/stock_repository.dart';
import 'screens/shell_screen.dart';
import 'state/stock_controller.dart';
import 'theme/app_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const HitungStokApp());
}

class HitungStokApp extends StatelessWidget {
  const HitungStokApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => StockController(PrefsStockRepository())..init(),
      child: MaterialApp(
        title: 'Hitung Stok',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        home: const ShellScreen(),
      ),
    );
  }
}
