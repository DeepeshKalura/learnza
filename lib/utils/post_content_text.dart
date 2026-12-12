import 'dart:convert';

import 'package:flutter_quill/flutter_quill.dart';

/// Plain-text body of a post for sharing/preview.
///
/// Current writers store plain text verbatim; legacy posts store
/// Delta JSON (always a JSON list - `Document.fromJson` takes a
/// `List`). Gate semantics:
/// - Undecodable or non-List JSON → the trimmed raw text as-is
///   (covers plain prose like `"[Draft] hello"` and `'{"a":1}'`,
///   which can never be legacy Delta).
/// - List-of-maps = Delta attempt: extract its text, or return ''
///   on parse failure rather than leaking raw JSON into a share.
/// Bare catch is intentional: also catches the debug AssertionError
/// for malformed Delta (missing trailing newline etc.).
String plainTextFromPostContent(String content) {
  final trimmed = content.trim();
  if (trimmed.isEmpty) return '';
  final Object? decoded;
  try {
    decoded = jsonDecode(trimmed);
  } catch (_) {
    return trimmed;
  }
  if (decoded is! List ||
      decoded.isEmpty ||
      !decoded.every((e) => e is Map)) {
    return trimmed;
  }
  try {
    return Document.fromJson(decoded).toPlainText().trim();
  } catch (_) {
    return '';
  }
}
