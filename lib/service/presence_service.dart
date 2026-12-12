import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/widgets.dart';

import '../utils/logger.dart';

/// Service for managing user presence using Firebase Realtime Database.
/// Uses onDisconnect() to reliably handle app crashes and force-closes.
class PresenceService with WidgetsBindingObserver {
  final FirebaseDatabase _database;
  final String _presencePath = 'status';

  String? _userId;
  bool _isOnline = false;

  PresenceService({
    FirebaseDatabase? database,
    FirebaseFirestore? firestore, // Kept for backward compat if needed
  }) : _database = database ?? FirebaseDatabase.instance;

  /// Initialize presence tracking for a user
  void initialize(String userId) {
    _userId = userId;
    WidgetsBinding.instance.addObserver(this);

    // Set up onDisconnect BEFORE setting online status
    final presenceRef = _database.ref('$_presencePath/$userId');
    presenceRef.onDisconnect().set({
      'isOnline': false,
      'lastSeen': ServerValue.timestamp,
    });

    // Set initial online status
    _setOnline();

    log.i('PresenceService initialized for user: $userId (RTDB-based)');
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.resumed:
        _setOnline();
        break;
      case AppLifecycleState.inactive:
      case AppLifecycleState.paused:
      case AppLifecycleState.detached:
      case AppLifecycleState.hidden:
        _setOffline();
        break;
    }
  }

  void _setOnline() {
    if (_isOnline || _userId == null) return;
    _isOnline = true;

    _database.ref('$_presencePath/$_userId').set({
      'isOnline': true,
      'lastSeen': ServerValue.timestamp,
    });

    log.d('Presence: User $_userId is now Online');
  }

  void _setOffline() {
    if (!_isOnline || _userId == null) return;
    _isOnline = false;

    _database.ref('$_presencePath/$_userId').set({
      'isOnline': false,
      'lastSeen': ServerValue.timestamp,
    });

    log.d('Presence: User $_userId is now Offline');
  }

  /// Call when user logs out to cleanup and set offline
  Future<void> signOut() async {
    _isOnline = false;

    if (_userId != null) {
      try {
        await _database.ref('$_presencePath/$_userId').set({
          'isOnline': false,
          'lastSeen': ServerValue.timestamp,
        });
        // Clear onDisconnect when manually signing out
        await _database.ref('$_presencePath/$_userId').onDisconnect().cancel();
        log.i('Presence set to offline on signOut (RTDB)');
      } catch (e) {
        log.e('Failed to update presence on signOut', error: e);
      }
    }

    _userId = null;
  }

  /// Dispose resources
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _userId = null;
  }
}
