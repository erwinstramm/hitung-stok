import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';

import '../engine/nine_router_client.dart';
import '../models/router_settings.dart';
import '../state/router_controller.dart';

class RouterSettingsScreen extends StatefulWidget {
  const RouterSettingsScreen({super.key});

  @override
  State<RouterSettingsScreen> createState() => _RouterSettingsScreenState();
}

class _RouterSettingsScreenState extends State<RouterSettingsScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _baseUrl;
  late final TextEditingController _apiKey;
  late final TextEditingController _model;
  late final TextEditingController _filter;
  bool _preferModel = true;
  bool _hideKey = true;
  bool _busy = false;
  String? _status;
  bool _statusOk = false;
  List<String> _models = const [];

  @override
  void initState() {
    super.initState();
    final settings = context.read<RouterController>().settings;
    _baseUrl = TextEditingController(text: settings.baseUrl);
    _apiKey = TextEditingController(text: settings.apiKey);
    _model = TextEditingController(text: settings.model);
    _filter = TextEditingController();
    _preferModel = settings.preferModel;
  }

  @override
  void dispose() {
    _baseUrl.dispose();
    _apiKey.dispose();
    _model.dispose();
    _filter.dispose();
    super.dispose();
  }

  RouterSettings get _draft => RouterSettings(
        baseUrl: _baseUrl.text.trim(),
        apiKey: _apiKey.text.trim(),
        model: _model.text.trim(),
        preferModel: _preferModel,
      );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final query = _filter.text.trim().toLowerCase();
    final matches = _models
        .where((id) => query.isEmpty || id.toLowerCase().contains(query))
        .take(8)
        .toList();
    return Scaffold(
      appBar: AppBar(title: const Text('Sambungan 9router')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          children: [
            Text(
              'Kunci dan alamat disimpan di HP ini. Foto dikirim hanya saat angka dikunci, satu gambar yang diperkecil.',
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _baseUrl,
              decoration: const InputDecoration(
                labelText: 'Alamat 9router',
                hintText: 'http://192.168.1.20:20128/v1',
              ),
              keyboardType: TextInputType.url,
              autocorrect: false,
              validator: (value) {
                final base = normalizeRouterBase(value ?? '');
                if (base.isEmpty) {
                  return 'Isi alamat komputer yang menjalankan 9router.';
                }
                final uri = Uri.tryParse(base);
                if (uri == null || !uri.hasScheme || uri.host.isEmpty) {
                  return 'Alamat belum lengkap. Contoh: http://192.168.1.20:20128/v1';
                }
                return null;
              },
            ),
            const SizedBox(height: 8),
            Text(
              'Jangan isi localhost. HP harus bisa membuka alamat komputer di jaringan yang sama.',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _apiKey,
              obscureText: _hideKey,
              decoration: InputDecoration(
                labelText: 'Kunci API',
                hintText: 'Kosongkan jika 9router tidak mewajibkan kunci',
                suffixIcon: IconButton(
                  tooltip: _hideKey ? 'Tampilkan kunci' : 'Sembunyikan kunci',
                  onPressed: () => setState(() => _hideKey = !_hideKey),
                  icon:
                      Icon(_hideKey ? Icons.visibility : Icons.visibility_off),
                ),
              ),
              autocorrect: false,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _model,
              decoration: const InputDecoration(
                labelText: 'Model',
                hintText: 'Nama model yang bisa membaca gambar',
              ),
              autocorrect: false,
              onChanged: (_) => setState(() {}),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Pilih atau ketik nama model.';
                }
                return null;
              },
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton(
                onPressed: _busy ? null : _loadModels,
                child: Text(_busy ? 'Menghubungi…' : 'Muat daftar model'),
              ),
            ),
            if (_status != null) ...[
              const SizedBox(height: 8),
              Text(
                _status!,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: _statusOk
                      ? theme.colorScheme.primary
                      : theme.colorScheme.error,
                ),
              ),
            ],
            if (matches.isNotEmpty) ...[
              const SizedBox(height: 8),
              TextField(
                controller: _filter,
                decoration: const InputDecoration(
                  labelText: 'Saring model',
                  isDense: true,
                ),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final id in matches)
                    ActionChip(
                      label: Text(id),
                      onPressed: () => setState(() => _model.text = id),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 20),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Selalu tanya 9router'),
              subtitle: Text(
                _preferModel
                    ? 'Setiap foto dikirim sekali. Angka lokal hanya cadangan jika 9router gagal.'
                    : '9router dipakai saat barang menumpuk, bentuk gagal, atau keyakinan di bawah ambang.',
              ),
              value: _preferModel,
              onChanged: (value) => setState(() => _preferModel = value),
            ),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton(
                onPressed: _busy ? null : _save,
                child: const Text('Simpan sambungan'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _loadModels() async {
    final baseError = _validateBaseOnly();
    if (baseError != null) {
      setState(() {
        _status = baseError;
        _statusOk = false;
      });
      return;
    }
    setState(() {
      _busy = true;
      _status = null;
    });
    final client = http.Client();
    try {
      final ids =
          await NineRouterClient(_draft, httpClient: client).fetchModelIds();
      if (!mounted) return;
      setState(() {
        _models = ids;
        _statusOk = true;
        _status = ids.isEmpty
            ? 'Terhubung, tetapi daftar model kosong.'
            : 'Terhubung. ${ids.length} model. Ketuk salah satu untuk memilih.';
      });
    } on FormatException catch (err) {
      if (!mounted) return;
      setState(() {
        _statusOk = false;
        _status = err.message;
      });
    } finally {
      client.close();
      if (mounted) setState(() => _busy = false);
    }
  }

  String? _validateBaseOnly() {
    final base = normalizeRouterBase(_baseUrl.text);
    final uri = Uri.tryParse(base);
    if (base.isEmpty || uri == null || !uri.hasScheme || uri.host.isEmpty) {
      return 'Isi alamat 9router sebelum memuat model.';
    }
    return null;
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final router = context.read<RouterController>();
    final navigator = Navigator.of(context);
    await router.save(_draft);
    if (!mounted) return;
    navigator.pop();
  }
}
