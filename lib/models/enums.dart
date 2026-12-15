enum SkuShape {
  round,
  cylinder,
  box,
  free;

  String get label => switch (this) {
        SkuShape.round => 'Bulat',
        SkuShape.cylinder => 'Silinder',
        SkuShape.box => 'Kotak',
        SkuShape.free => 'Bebas',
      };

  static SkuShape parse(String raw) {
    for (final shape in SkuShape.values) {
      if (shape.name == raw) return shape;
    }
    return SkuShape.free;
  }
}

enum CountMode {
  scattered,
  pile;

  String get label => switch (this) {
        CountMode.scattered => 'Ceceran',
        CountMode.pile => 'Tumpukan',
      };

  static CountMode parse(String raw) {
    for (final mode in CountMode.values) {
      if (mode.name == raw) return mode;
    }
    return CountMode.scattered;
  }
}

enum CountPath {
  local,
  review,
  cache,
  model;

  String get label => switch (this) {
        CountPath.local => 'lokal',
        CountPath.review => 'koreksi',
        CountPath.cache => 'tersimpan',
        CountPath.model => 'model',
      };

  static CountPath parse(String raw) {
    for (final path in CountPath.values) {
      if (path.name == raw) return path;
    }
    return CountPath.review;
  }
}
