import 'dart:io';

import 'package:file_selector/file_selector.dart' show getSaveLocation;
import 'package:flutter/services.dart';

Future<void> saveDownload(Stream<List<int>> bytes, String name) async {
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
      await const MethodChannel('com.ljy.app/host')
          .invokeMethod<String>('exportFile', file.path);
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
