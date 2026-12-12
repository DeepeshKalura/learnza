import 'dart:developer' as developer;

import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/foundation.dart';

import '../model/app_enums.dart';
import '../model/books/books_model.dart';
import 'firebase_service.dart';

class AnnasArchieveService {
  final FirebaseFunctions _functions = FirebaseFunctions.instance;
  final Environment environment;

  AnnasArchieveService({this.environment = Environment.production}) {
    // Same fail-closed gate as FirebaseService/CloudFunctionsService:
    // development define + debug only; production default is untouched.
    // (Both services call useFunctionsEmulator on the same singleton
    // with identical values - idempotent.)
    if (environment == Environment.development && kDebugMode) {
      _functions.useFunctionsEmulator(
        emulatorHostForDefine(
          override: const String.fromEnvironment(
            'EMULATOR_HOST',
            defaultValue: '',
          ),
        ),
        5001,
      );
    }
  }

  Future<List<BooksModel>> searchBooks({
    required String searchQuery,
    String content = "",
    String sort = "",
    String fileType = "pdf",
    bool enableFilters = true,
  }) async {
    try {
      final HttpsCallable callable = _functions.httpsCallable(
        'search_anna_archive',
      );
      final response = await callable.call({
        'query': searchQuery,
        'content': content,
        'sort': sort,
        'fileType': fileType,
        'enableFilters': enableFilters,
      });

      final List<dynamic> booksData = response.data['books'];
      return booksData.map((data) {
        return BooksModel(
          id: data['id'],
          bookTitle: data['bookTitle'],
          author: List<String>.from(data['author']),
          thumbnail: data['thumbnail'],
          bookUrl: data['bookUrl'],
          publisher: data['publisher'],
          language: data['language'],
          isActive: data['isActive'],
          founded: data['founded'],
          createdAt: DateTime.now(),
          description: data['description'],
        );
      }).toList();
    } catch (e, s) {
      developer.log('Error searching books: $e', error: e, stackTrace: s);
      rethrow;
    }
  }

  Future<Map<String?, String?>> getDownloadUrl(String? url) async {
    if (url == null) {
      return {"url": null, "description": " "};
    }
    try {
      final HttpsCallable callable = _functions.httpsCallable(
        'get_anna_archive_download_url',
      );
      final response = await callable.call({'url': url});

      return {
        "url": response.data['url'],
        "description": response.data['description'],
      };
    } catch (e, s) {
      developer.log('Error getting download URL: $e', error: e, stackTrace: s);
      rethrow;
    }
  }
}
