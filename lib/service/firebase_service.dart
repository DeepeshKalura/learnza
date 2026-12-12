import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';

import '../model/app_enums.dart';

/// Resolves the emulator host: explicit EMULATOR_HOST override wins
/// (physical device = LAN IP); else Android emulator in debug =
/// 10.0.2.2; else localhost. Pure/testable (platform/debug injectable).
String emulatorHostForDefine({
  String override = '',
  TargetPlatform? platform,
  bool? debug,
}) {
  if (override.isNotEmpty) return override;
  final isDebug = debug ?? kDebugMode;
  final plat = platform ?? defaultTargetPlatform;
  return isDebug && plat == TargetPlatform.android ? '10.0.2.2' : 'localhost';
}

class FirebaseService {
  final Environment environment;
  final FirebaseAuth auth = FirebaseAuth.instance;
  final FirebaseStorage storage = FirebaseStorage.instance;
  final FirebaseFirestore database = FirebaseFirestore.instance;
  final FirebaseDatabase extradb = FirebaseDatabase.instance;

  FirebaseService({required this.environment}) {
    // kDebugMode gate: even a release/profile build manually passed
    // --dart-define=APP_ENV=development still talks to real Firebase.
    if (environment == Environment.development && kDebugMode) {
      _connectToEmulator();
    }
  }

  void _connectToEmulator() {
    const override = String.fromEnvironment('EMULATOR_HOST', defaultValue: '');
    final host = emulatorHostForDefine(override: override);
    auth.useAuthEmulator(host, 9099);
    database.useFirestoreEmulator(host, 8080);
    extradb.useDatabaseEmulator(host, 9000);
    storage.useStorageEmulator(host, 9199);
  }
}
