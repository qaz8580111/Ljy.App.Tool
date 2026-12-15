import 'dart:io';
import 'dart:ui' show Rect;

import 'package:cross_file/cross_file.dart';
import 'package:file_selector/file_selector.dart' show getSaveLocation;
import 'package:share_plus/share_plus.dart' show ShareParams, SharePlus;

Future<void> saveDownload(
  Stream<List<int>> bytes,
  String name,
  Rect? sharePositionOrigin,
) async {
  if (!Platform.isIOS &&
      !Platform.isMacOS &&
      !Platform.isWindows &&
      !Platform.isLinux) {
    throw UnsupportedError('Unsupported download platform');
  }
  final directory = await Directory.systemTemp.createTemp('sys-file-');
  final file = File.fromUri(
    directory.uri.resolveUri(Uri(pathSegments: [name])),
  );
  try {
    final sink = file.openWrite();
    try {
      await sink.addStream(bytes);
    } finally {
      await sink.close();
    }
    if (Platform.isIOS) {
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path, mimeType: 'application/octet-stream')],
          sharePositionOrigin: sharePositionOrigin,
        ),
      );
      return;
    }
    final location = await getSaveLocation(suggestedName: name);
    if (location != null) await file.copy(location.path);
  } finally {
    try {
      await directory.delete(recursive: true);
    } on FileSystemException {
      // Temp cleanup should not mask the transfer or save result.
    }
  }
}
