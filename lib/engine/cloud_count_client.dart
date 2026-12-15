import 'dart:typed_data';

/// Titik sambung model vision cloud.
///
/// Dipanggil hanya setelah router memutuskan satu frame kunci perlu model.
/// Klien yang nanti dihubungkan mengirim satu gambar (sisi panjang 768 px)
/// dan membaca JSON jumlah yang terlihat. Tanpa konfigurasi, tidak ada panggilan.
abstract class CloudCountClient {
  bool get isConfigured;

  Future<int?> countVisible({
    required Uint8List jpegBytes,
    required String skuName,
    required String shapeLabel,
  });
}

class UnconfiguredCloudCountClient implements CloudCountClient {
  const UnconfiguredCloudCountClient();

  @override
  bool get isConfigured => false;

  @override
  Future<int?> countVisible({
    required Uint8List jpegBytes,
    required String skuName,
    required String shapeLabel,
  }) async {
    return null;
  }
}
