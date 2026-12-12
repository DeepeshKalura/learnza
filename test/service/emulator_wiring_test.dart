import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:learnza/model/app_enums.dart';
import 'package:learnza/service/cloud_functions_service.dart';
import 'package:learnza/service/firebase_service.dart';

void main() {
  group('environmentFromDefine (fail-closed)', () {
    test("'development' maps to development", () {
      expect(environmentFromDefine('development'), Environment.development);
    });

    test('absent/empty/production/misspelled all stay production', () {
      for (final value in ['', 'production', 'devlopement', 'staging']) {
        expect(
          environmentFromDefine(value),
          Environment.production,
          reason: 'value: "$value"',
        );
      }
    });
  });

  group('emulatorHostForDefine', () {
    test('explicit override always wins', () {
      expect(
        emulatorHostForDefine(
          override: '192.168.1.10',
          platform: TargetPlatform.android,
          debug: true,
        ),
        '192.168.1.10',
      );
    });

    test('Android emulator in debug resolves to 10.0.2.2', () {
      expect(
        emulatorHostForDefine(platform: TargetPlatform.android, debug: true),
        '10.0.2.2',
      );
    });

    test('Android release falls back to localhost', () {
      expect(
        emulatorHostForDefine(platform: TargetPlatform.android, debug: false),
        'localhost',
      );
    });

    test('non-Android debug stays localhost', () {
      expect(
        emulatorHostForDefine(platform: TargetPlatform.macOS, debug: true),
        'localhost',
      );
    });
  });

  group('createNewUserUrlFor', () {
    test('production always uses the prod URL', () {
      expect(
        createNewUserUrlFor(
          environment: Environment.production,
          host: '10.0.2.2',
          debug: true,
        ),
        CloudFunctionsService.createNewUser,
      );
    });

    test('development debug uses the emulator URL on the given host', () {
      expect(
        createNewUserUrlFor(
          environment: Environment.development,
          host: '10.0.2.2',
          debug: true,
        ),
        'http://10.0.2.2:5001/learnza/us-central1/create_new_user_by_admin',
      );
    });

    test('development non-debug stays production (fail-closed)', () {
      expect(
        createNewUserUrlFor(
          environment: Environment.development,
          host: '10.0.2.2',
          debug: false,
        ),
        CloudFunctionsService.createNewUser,
      );
    });
  });
}
