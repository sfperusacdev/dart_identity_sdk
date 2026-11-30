import 'dart:io';
import 'package:path/path.dart' as p;

class ApkDownloadCache {
  static Future<bool> isComplete(File file, int? expectedSize) async {
    if (!await file.exists()) return false;
    final size = await file.length();
    if (size <= 0) return false;
    if (expectedSize != null && expectedSize > 0) return size == expectedSize;
    final marker = File('${file.path}.complete');
    if (!await marker.exists()) return false;
    return int.tryParse(await marker.readAsString()) == size;
  }

  static Future<void> download(
    File file,
    int? expectedSize,
    Future<void> Function(File partial) write,
  ) async {
    final marker = File('${file.path}.complete');
    if (await marker.exists()) await marker.delete();
    // A unique staging directory also isolates simultaneous downloads.
    final staging = await file.parent.createTemp('apk-');
    final partial = File(p.join(staging.path, 'download.part'));
    try {
      await write(partial);
      final size = await partial.length();
      if (size <= 0 ||
          (expectedSize != null && expectedSize > 0 && size != expectedSize)) {
        throw 'Descarga incompleta. Vuelve a intentar para descargar el APK nuevamente.';
      }
      await partial.rename(file.path);
      await marker.writeAsString('$size', flush: true);
    } finally {
      await staging.delete(recursive: true);
    }
  }
}
