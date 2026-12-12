import 'dart:io';

import 'package:firebase_storage/firebase_storage.dart' as firebase_storage;
import 'package:flutter_test/flutter_test.dart';
import 'package:learnza/service/errors/file_service_errors.dart';
import 'package:learnza/service/file_service.dart';
import 'package:learnza/service/firebase_service.dart';
import 'package:mocktail/mocktail.dart';

// --- MOCKS using Mocktail ---

class MockFirebaseService extends Mock implements FirebaseService {}

class MockFirebaseStorage extends Mock
    implements firebase_storage.FirebaseStorage {}

class MockReference extends Mock implements firebase_storage.Reference {}

class MockFile extends Mock implements File {}

void main() {
  late FileService fileService;
  late MockFirebaseService mockFirebaseService;
  late MockFirebaseStorage mockFirebaseStorage;
  late MockReference mockReference;
  late MockFile mockFile;

  setUp(() {
    registerFallbackValue(File('dummy.jpg'));
    registerFallbackValue(MockReference());

    mockFirebaseService = MockFirebaseService();
    mockFirebaseStorage = MockFirebaseStorage();
    mockReference = MockReference();
    mockFile = MockFile();

    when(() => mockFirebaseService.storage).thenReturn(mockFirebaseStorage);
    when(() => mockFirebaseStorage.ref()).thenReturn(mockReference);
    when(() => mockReference.child(any())).thenReturn(mockReference);
    // NOTE: no putFile return stub here - UploadTask extends Future, and
    // mocktail rejects thenReturn for Future-returning methods. Tests
    // below stub the synchronous throw paths instead.

    fileService = FileService(firebaseService: mockFirebaseService);
  });

  // Success-path tests are deferred: UploadTask extends Future, and
  // stubbing its `then` for `await` is unreliable with mocktail. Revisit
  // if FileService gains an injectable upload seam. The tests below
  // cover the pre-upload size check and synchronous putFile failures,
  // which never reach the awaited UploadTask.
  group('uploadFile', () {
    test(
      'should throw FileSizeLimitExceededException if file size is over limit',
      () async {
        when(() => mockFile.length()).thenAnswer(
          (_) async => (FileService.maxFileSizeMB + 1) * 1024 * 1024,
        );

        await expectLater(
          () => fileService.uploadFile(mockFile, 'test_path'),
          throwsA(isA<FileSizeLimitExceededException>()),
        );
        verifyNever(() => mockReference.putFile(any()));
      },
    );

    test(
      'should throw an Exception if FirebaseStorage.putFile fails',
      () async {
        when(() => mockFile.path).thenReturn('/tmp/some/file.jpg');
        when(() => mockFile.length()).thenAnswer((_) async => 5 * 1024 * 1024);
        when(() => mockReference.putFile(any())).thenThrow(
          firebase_storage.FirebaseException(
            plugin: 'storage',
            message: 'Permission denied',
          ),
        );

        await expectLater(
          () => fileService.uploadFile(mockFile, 'test_path'),
          throwsA(
            isA<Exception>().having(
              (e) => e.toString(),
              'message',
              contains('Failed to upload'),
            ),
          ),
        );
      },
    );

    test('should wrap unexpected putFile errors', () async {
      when(() => mockFile.path).thenReturn('/tmp/some/file.jpg');
      when(() => mockFile.length()).thenAnswer((_) async => 5 * 1024 * 1024);
      when(() => mockReference.putFile(any())).thenThrow(StateError('boom'));

      await expectLater(
        () => fileService.uploadFile(mockFile, 'test_path'),
        throwsA(
          isA<Exception>().having(
            (e) => e.toString(),
            'message',
            contains('unexpected error'),
          ),
        ),
      );
    });
  });
}
