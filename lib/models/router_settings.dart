class RouterSettings {
  const RouterSettings({
    this.baseUrl = '',
    this.apiKey = '',
    this.model = '',
    this.preferModel = true,
  });

  final String baseUrl;
  final String apiKey;
  final String model;

  /// Setiap foto dikirim sekali ke 9router. Jika mati, model hanya dipanggil saat hitungan lokal ragu.
  final bool preferModel;

  bool get isConfigured =>
      normalizeRouterBase(baseUrl).isNotEmpty && model.trim().isNotEmpty;

  RouterSettings copyWith({
    String? baseUrl,
    String? apiKey,
    String? model,
    bool? preferModel,
  }) {
    return RouterSettings(
      baseUrl: baseUrl ?? this.baseUrl,
      apiKey: apiKey ?? this.apiKey,
      model: model ?? this.model,
      preferModel: preferModel ?? this.preferModel,
    );
  }

  Map<String, Object> toJson() => {
        'baseUrl': baseUrl,
        'apiKey': apiKey,
        'model': model,
        'preferModel': preferModel,
      };

  factory RouterSettings.fromJson(Map<String, dynamic> json) {
    return RouterSettings(
      baseUrl: json['baseUrl'] as String? ?? '',
      apiKey: json['apiKey'] as String? ?? '',
      model: json['model'] as String? ?? '',
      preferModel: json['preferModel'] as bool? ?? true,
    );
  }
}

String normalizeRouterBase(String raw) {
  var value = raw.trim();
  while (value.endsWith('/')) {
    value = value.substring(0, value.length - 1);
  }
  if (value.isEmpty) return '';
  if (!value.endsWith('/v1')) value = '$value/v1';
  return value;
}
