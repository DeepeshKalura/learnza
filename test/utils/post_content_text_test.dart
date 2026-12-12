import 'package:flutter_test/flutter_test.dart';
import 'package:learnza/utils/post_content_text.dart';

void main() {
  group('plainTextFromPostContent', () {
    test('plain text passes through trimmed', () {
      expect(plainTextFromPostContent('Hello world'), 'Hello world');
      expect(plainTextFromPostContent('  Hello world  '), 'Hello world');
      expect(
        plainTextFromPostContent('line one\nline two'),
        'line one\nline two',
      );
    });

    test('empty and whitespace-only become empty', () {
      expect(plainTextFromPostContent(''), '');
      expect(plainTextFromPostContent('   '), '');
    });

    test('single-op Delta extracts text', () {
      expect(
        plainTextFromPostContent(r'[{"insert":"Hello legacy\n"}]'),
        'Hello legacy',
      );
    });

    test('multi-op Delta concatenates inserts', () {
      expect(
        plainTextFromPostContent(
          r'[{"insert":"Bold ","attributes":{"bold":true}},{"insert":"plain\n"}]',
        ),
        'Bold plain',
      );
    });

    test('newline-only Delta becomes empty', () {
      expect(plainTextFromPostContent(r'[{"insert":"\n"}]'), '');
    });

    test('bracketed plain text is not Delta', () {
      expect(plainTextFromPostContent('[Draft] hello'), '[Draft] hello');
    });

    test('JSON object text passes through (never legacy Delta)', () {
      expect(plainTextFromPostContent('{"a":1}'), '{"a":1}');
    });

    test('non-map JSON list passes through', () {
      expect(plainTextFromPostContent('[1,2,3]'), '[1,2,3]');
      expect(plainTextFromPostContent('[]'), '[]');
    });

    test('malformed Delta-shaped lists are suppressed, never leaked', () {
      expect(plainTextFromPostContent(r'[{"foo":1}]'), '');
      expect(plainTextFromPostContent(r'[{"insert":123}]'), '');
    });

    test('Delta missing trailing newline is suppressed under test asserts', () {
      // Document.fromJson asserts on a missing trailing '\n' in
      // debug/test; the bare catch converts it to ''.
      expect(plainTextFromPostContent(r'[{"insert":"no-newline"}]'), '');
    });
  });
}
