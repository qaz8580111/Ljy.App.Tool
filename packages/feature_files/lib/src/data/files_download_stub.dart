import 'dart:ui' show Rect;

Future<void> saveDownload(
  Stream<List<int>> bytes,
  String name,
  Rect? sharePositionOrigin,
) async {
  throw UnsupportedError('Unsupported download platform');
}
