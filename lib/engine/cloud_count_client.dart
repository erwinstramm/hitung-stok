import 'dart:typed_data';

class CloudCountResult {
  const CloudCountResult({this.visible, this.error});

  final int? visible;
  final String? error;

  bool get ok => visible != null && error == null;
}

/// Dipanggil setelah satu frame dikunci, bukan untuk setiap frame live.
abstract class CloudCountClient {
  bool get isConfigured;

  Future<CloudCountResult> countVisible({
    required Uint8List jpegBytes,
    required String skuName,
    required String shapeLabel,
    required bool pile,
  });
}

class UnconfiguredCloudCountClient implements CloudCountClient {
  const UnconfiguredCloudCountClient();

  @override
  bool get isConfigured => false;

  @override
  Future<CloudCountResult> countVisible({
    required Uint8List jpegBytes,
    required String skuName,
    required String shapeLabel,
    required bool pile,
  }) async {
    return const CloudCountResult();
  }
}
