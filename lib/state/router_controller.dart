import 'package:flutter/foundation.dart';

import '../data/router_settings_store.dart';
import '../models/router_settings.dart';

class RouterController extends ChangeNotifier {
  RouterController(this._store);

  final RouterSettingsStore _store;
  RouterSettings settings = const RouterSettings();
  bool loading = true;

  Future<void> init() async {
    settings = await _store.load();
    loading = false;
    notifyListeners();
  }

  Future<void> save(RouterSettings next) async {
    settings = next;
    notifyListeners();
    await _store.save(next);
  }
}
