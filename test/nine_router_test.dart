import 'package:flutter_test/flutter_test.dart';
import 'package:hitung_stok/engine/count_pipeline.dart';
import 'package:hitung_stok/engine/nine_router_client.dart';
import 'package:hitung_stok/models/enums.dart';
import 'package:hitung_stok/models/router_settings.dart';

void main() {
  test('alamat 9router dilengkapi /v1', () {
    expect(
      normalizeRouterBase('http://192.168.1.20:20128/'),
      'http://192.168.1.20:20128/v1',
    );
    expect(
      normalizeRouterBase('http://192.168.1.20:20128/v1'),
      'http://192.168.1.20:20128/v1',
    );
  });

  test('jawaban model dibaca dari JSON visible', () {
    expect(parseVisibleCount('{"visible": 12}'), 12);
    expect(parseVisibleCount('```json\n{"count": 4}\n```'), 4);
    expect(parseVisibleCount('visible: 7'), 7);
    expect(parseVisibleCount('tidak yakin'), isNull);
  });

  test('sambungan kosong tidak mengirim foto', () {
    const settings = RouterSettings();
    expect(settings.isConfigured, isFalse);
    expect(
      shouldAskModel(
        path: CountPath.model,
        preferModel: true,
        configured: settings.isConfigured,
        hasImage: true,
      ),
      isFalse,
    );
  });

  test('mode hemat hanya mengirim saat jalur model', () {
    expect(
      shouldAskModel(
        path: CountPath.local,
        preferModel: false,
        configured: true,
        hasImage: true,
      ),
      isFalse,
    );
    expect(
      shouldAskModel(
        path: CountPath.model,
        preferModel: false,
        configured: true,
        hasImage: true,
      ),
      isTrue,
    );
  });
}
