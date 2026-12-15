import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:image/image.dart' as im;

import '../models/router_settings.dart';
import 'cloud_count_client.dart';

class NineRouterClient implements CloudCountClient {
  NineRouterClient(this.settings, {http.Client? httpClient})
      : _http = httpClient ?? http.Client();

  final RouterSettings settings;
  final http.Client _http;

  @override
  bool get isConfigured => settings.isConfigured;

  Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        if (settings.apiKey.trim().isNotEmpty)
          'Authorization': 'Bearer ${settings.apiKey.trim()}',
      };

  Uri _uri(String suffix) {
    final base = normalizeRouterBase(settings.baseUrl);
    return Uri.parse('$base/$suffix');
  }

  Future<List<String>> fetchModelIds() async {
    final http.Response response;
    try {
      response = await _http
          .get(_uri('models'), headers: _headers)
          .timeout(const Duration(seconds: 20));
    } on Object {
      throw const FormatException(
        '9router tidak terjangkau. Periksa alamat komputer dan pastikan HP satu jaringan.',
      );
    }
    if (response.statusCode == 401) {
      throw const FormatException(
          'Kunci API ditolak. Periksa kunci di 9router.');
    }
    if (response.statusCode >= 400) {
      throw FormatException(
        '9router menolak permintaan (${response.statusCode}). Periksa alamat /v1.',
      );
    }
    final decoded = jsonDecode(response.body);
    final data = decoded is Map ? decoded['data'] : null;
    if (data is! List) {
      throw const FormatException('Daftar model dari 9router tidak dikenali.');
    }
    final ids = <String>[];
    for (final item in data) {
      if (item is Map &&
          item['id'] is String &&
          (item['id'] as String).isNotEmpty) {
        ids.add(item['id'] as String);
      }
    }
    ids.sort();
    return ids;
  }

  @override
  Future<CloudCountResult> countVisible({
    required Uint8List jpegBytes,
    required String skuName,
    required String shapeLabel,
    required bool pile,
  }) async {
    if (!isConfigured) return const CloudCountResult();
    final jpeg = shrinkJpeg(jpegBytes);
    final prompt = pile
        ? 'Hitung $skuName ($shapeLabel) yang terlihat di permukaan tumpukan. Jangan mengira jumlah lapis. Jawab hanya JSON {"visible": angka}.'
        : 'Hitung $skuName ($shapeLabel) yang terlihat di foto. Barang tertutup penuh tidak dihitung. Jawab hanya JSON {"visible": angka}.';
    final body = jsonEncode({
      'model': settings.model.trim(),
      'temperature': 0,
      'max_tokens': 80,
      'messages': [
        {
          'role': 'user',
          'content': [
            {'type': 'text', 'text': prompt},
            {
              'type': 'image_url',
              'image_url': {
                'url': 'data:image/jpeg;base64,${base64Encode(jpeg)}',
              },
            },
          ],
        },
      ],
    });
    final http.Response response;
    try {
      response = await _http
          .post(_uri('chat/completions'), headers: _headers, body: body)
          .timeout(const Duration(seconds: 45));
    } on Object {
      return const CloudCountResult(
        error:
            '9router tidak menjawab. Periksa alamat komputer, lalu ulangi dari kamera.',
      );
    }
    if (response.statusCode == 401) {
      return const CloudCountResult(
        error: 'Kunci API ditolak. Perbarui kunci di sambungan 9router.',
      );
    }
    if (response.statusCode >= 400) {
      return CloudCountResult(
        error: _httpError(response.statusCode, response.body),
      );
    }
    final content = _messageContent(response.body);
    final visible = content == null ? null : parseVisibleCount(content);
    if (visible == null) {
      return const CloudCountResult(
        error:
            'Jawaban 9router tidak berisi jumlah. Ulangi foto, atau isi jumlah manual.',
      );
    }
    return CloudCountResult(visible: visible);
  }
}

String _httpError(int status, String body) {
  final decoded = _tryJson(body);
  final error = decoded is Map ? decoded['error'] : null;
  final message = error is Map ? error['message'] : null;
  if (message is String && message.isNotEmpty) {
    if (status == 404) {
      return 'Model tidak ditemukan di 9router. Pilih model lain yang bisa membaca gambar.';
    }
    return '9router menolak foto ($status). Coba model vision lain.';
  }
  if (status == 404) {
    return 'Model tidak ditemukan di 9router. Pilih model lain yang bisa membaca gambar.';
  }
  return '9router menolak foto ($status). Periksa model, lalu ulangi.';
}

Object? _tryJson(String body) {
  try {
    return jsonDecode(body);
  } on FormatException {
    return null;
  }
}

String? _messageContent(String body) {
  final decoded = _tryJson(body);
  if (decoded is! Map) return null;
  final choices = decoded['choices'];
  if (choices is! List || choices.isEmpty || choices.first is! Map) return null;
  final message = (choices.first as Map)['message'];
  if (message is! Map) return null;
  final content = message['content'];
  if (content is String) return content;
  if (content is List) {
    final buffer = StringBuffer();
    for (final part in content) {
      if (part is Map && part['text'] is String) buffer.write(part['text']);
    }
    final text = buffer.toString();
    return text.isEmpty ? null : text;
  }
  return null;
}

int? parseVisibleCount(String content) {
  final fenced = RegExp(r'```(?:json)?\s*([\s\S]*?)```').firstMatch(content);
  final source = fenced?.group(1) ?? content;
  final object = RegExp(r'\{[\s\S]*\}').firstMatch(source)?.group(0);
  if (object != null) {
    final decoded = _tryJson(object);
    if (decoded is Map) {
      final value = decoded['visible'] ?? decoded['count'];
      if (value is num) return value.round().clamp(0, 100000);
    }
  }
  final labeled = RegExp(
    r'(?:visible|count|jumlah)\D{0,8}(\d+)',
    caseSensitive: false,
  ).firstMatch(source);
  if (labeled != null) return int.parse(labeled.group(1)!);
  final bare = RegExp(r'^\s*(\d+)\s*$').firstMatch(source);
  if (bare != null) return int.parse(bare.group(1)!);
  return null;
}

Uint8List shrinkJpeg(Uint8List bytes, {int maxEdge = 768}) {
  final decoded = im.decodeImage(bytes);
  if (decoded == null) return bytes;
  final oriented = im.bakeOrientation(decoded);
  final longest =
      oriented.width > oriented.height ? oriented.width : oriented.height;
  final sized = longest <= maxEdge
      ? oriented
      : im.copyResize(
          oriented,
          width: oriented.width >= oriented.height ? maxEdge : null,
          height: oriented.height > oriented.width ? maxEdge : null,
        );
  return im.encodeJpg(sized, quality: 80);
}
