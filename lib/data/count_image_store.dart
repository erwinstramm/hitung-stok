import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

class CountImageStore {
  Future<String> persist(Uint8List bytes, String filename) async {
    final root = await getApplicationDocumentsDirectory();
    final folder = Directory('${root.path}/counts');
    await folder.create(recursive: true);
    final file = File('${folder.path}/$filename');
    await file.writeAsBytes(bytes, flush: true);
    return file.path;
  }
}
