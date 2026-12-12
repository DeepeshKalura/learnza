import 'dart:convert';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../model/app_enums.dart';
import 'firebase_service.dart';

const _emulatorHostOverride = String.fromEnvironment(
  'EMULATOR_HOST',
  defaultValue: '',
);

/// URL for the raw-HTTP create-user function: emulator in gated
/// development debug builds, production otherwise. Pure/testable.
/// (Python function is on_request, not a callable, so it needs a URL
/// override rather than httpsCallable routing.)
String createNewUserUrlFor({
  required Environment environment,
  required String host,
  bool? debug,
}) {
  final isDebug = debug ?? kDebugMode;
  if (environment == Environment.development && isDebug) {
    return 'http://$host:5001/learnza/us-central1/create_new_user_by_admin';
  }
  return CloudFunctionsService.createNewUser;
}

class CloudFunctionsService {
  final FirebaseFunctions functions = FirebaseFunctions.instance;
  final Environment environment;

  CloudFunctionsService({this.environment = Environment.production}) {
    if (environment == Environment.development && kDebugMode) {
      connectToEmulator();
    }
  }

  void connectToEmulator() {
    functions.useFunctionsEmulator(
      emulatorHostForDefine(override: _emulatorHostOverride),
      5001,
    );
  }

  static const String createNewUser =
      'https://us-central1-learnza.cloudfunctions.net/create_new_user_by_admin';

  Future<Map<String, dynamic>> createUserByAdmin({
    required String email,
    required String role,
    required String fullName,
  }) async {
    try {
      final response = await http.post(
        Uri.parse(
          createNewUserUrlFor(
            environment: environment,
            host: emulatorHostForDefine(override: _emulatorHostOverride),
          ),
        ),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({'email': email, 'role': role, 'fullName': fullName}),
      );

      // functions/main.py create_new_user_by_admin returns 201 on success
      // (400/405/500 on errors) - accept the 2xx range, not just 200.
      if (response.statusCode >= 200 && response.statusCode < 300) {
        final data = json.decode(response.body);
        return {'success': true, 'data': data};
      } else {
        return {
          'success': false,
          'error': 'Error: ${response.statusCode} ${response.body}',
        };
      }
    } catch (e) {
      return {'success': false, 'error': e.toString()};
    }
  }
}
