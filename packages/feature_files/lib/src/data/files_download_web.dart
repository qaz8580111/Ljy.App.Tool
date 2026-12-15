import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';
import 'dart:ui' show Rect;

import 'package:web/web.dart' as web;

Future<void> saveDownload(
  Stream<List<int>> bytes,
  String name,
  Rect? sharePositionOrigin,
) async {
  final parts = <JSAny>[];
  await for (final chunk in bytes) {
    parts.add((chunk is Uint8List ? chunk : Uint8List.fromList(chunk)).toJS);
  }
  final blob = web.Blob(
    parts.toJS,
    web.BlobPropertyBag(type: 'application/octet-stream'),
  );
  final url = web.URL.createObjectURL(blob);
  final anchor = web.HTMLAnchorElement()..href = url;
  try {
    anchor.download = name;
    anchor.style.display = 'none';
    web.document.body?.appendChild(anchor);
    anchor.click();
  } finally {
    anchor.remove();
    // Let the browser start consuming the object URL before revoking it.
    Timer(const Duration(seconds: 30), () => web.URL.revokeObjectURL(url));
  }
}
