import 'dart:convert';

import 'package:http_parser/http_parser.dart';

// RFC 6266: parse the entire field (including quoted semicolons and escapes)
// before using any of its parameters. An invalid field is treated as absent.
String? dispositionFileName(String? header) {
  if (header == null || RegExp(r'[\r\n]').hasMatch(header)) return null;
  const token = r"[!#$%&'*+.^_`|~0-9A-Za-z-]+";
  final type = RegExp('^[ \\t]*($token)').firstMatch(header);
  if (type == null || type[1]!.toLowerCase() != 'attachment') return null;
  final parameter = RegExp(
    '[ \\t]*;[ \\t]*($token)[ \\t]*=[ \\t]*("(?:[^"\\\\\r\n]|\\\\[^\r\n])*"|$token)',
  );
  final values = <String, String>{};
  var offset = type.end;
  while (header.substring(offset).trim().isNotEmpty) {
    final match = parameter.matchAsPrefix(header, offset);
    if (match == null) return null;
    final key = match[1]!.toLowerCase();
    if (values.containsKey(key)) return null;
    values[key] = match[2]!;
    offset = match.end;
  }
  final extended = values['filename*'];
  if (extended != null) {
    final match = RegExp(
      r"^(UTF-8|ISO-8859-1)'[A-Za-z0-9-]*'((?:[A-Za-z0-9!#$&+.^_`|~-]|%[0-9A-Fa-f]{2})+)$",
      caseSensitive: false,
    ).firstMatch(extended);
    if (match != null) {
      final bytes = <int>[];
      final text = match[2]!;
      for (var i = 0; i < text.length; i++) {
        if (text[i] == '%') {
          bytes.add(int.parse(text.substring(i + 1, i + 3), radix: 16));
          i += 2;
        } else {
          bytes.add(text.codeUnitAt(i));
        }
      }
      try {
        final decoded = match[1]!.toLowerCase() == 'utf-8'
            ? utf8.decode(bytes)
            : latin1.decode(bytes);
        final safe = safeFileName(decoded);
        if (safe != null) return safe;
      } on FormatException {
        // Try the legacy parameter below.
      }
    }
  }
  final legacy = values['filename'];
  if (legacy == null) return null;
  return safeFileName(
    legacy.startsWith('"')
        ? legacy
              .substring(1, legacy.length - 1)
              .replaceAllMapped(RegExp(r'\\(.)'), (m) => m[1]!)
        : legacy,
  );
}

String? safeFileName(String name) {
  if (RegExp(r'[\x00-\x1f\x7f-\x9f\u202a-\u202e\u2066-\u2069]')
      .hasMatch(name)) {
    return null;
  }
  final leaf = name.split(RegExp(r'[/\\]')).last.trim();
  if (leaf.isEmpty || leaf == '.' || leaf == '..') return null;
  final safe = leaf
      .replaceAll(RegExp(r'[<>:"|?*]'), '_')
      .replaceFirst(RegExp(r'[ .]+$'), '');
  if (safe.isEmpty ||
      safe.startsWith('.') ||
      utf8.encode(safe).length > 255 ||
      RegExp(
        r'^(CON|PRN|AUX|NUL|COM[1-9¹²³]|LPT[1-9¹²³])(?:\s*\.|$)',
        caseSensitive: false,
      ).hasMatch(safe)) {
    return null;
  }
  return safe;
}

String? mediaType(String? header) {
  if (header == null) return null;
  try {
    return MediaType.parse(header).mimeType.toLowerCase();
  } on FormatException {
    return null;
  }
}
