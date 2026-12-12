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
    _isOnline = false;
    // Dedupe: initialize() may run again on re-login; registering the
    // same observer twice would double-fire lifecycle callbacks.
    WidgetsBinding.instance.removeObserver(this);
    WidgetsBinding.instance.addObserver(this);

    // Set up onDisconnect BEFORE setting online status
    unawaited(_armOnDisconnect(userId));

    // Set initial online status
    unawaited(_setOnline());

    log.i('PresenceService initialized for user: $userId (RTDB-based)');
  }

  Future<void> _armOnDisconnect(String userId) async {
    try {
      await _database.ref('$_presencePath/$userId').onDisconnect().set({
        'isOnline': false,
        'lastSeen': ServerValue.timestamp,
      });
    } catch (e, s) {
      log.e('Failed to arm presence onDisconnect', error: e, stackTrace: s);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.resumed:
        unawaited(_setOnline());
        break;
      case AppLifecycleState.inactive:
      case AppLifecycleState.paused:
      case AppLifecycleState.detached:
      case AppLifecycleState.hidden:
        unawaited(_setOffline());
        break;
    }
  }

  Future<void> _setOnline() async {
    if (_isOnline || _userId == null) return;
    final uid = _userId!;
    try {
      await _database.ref('$_presencePath/$uid').set({
        'isOnline': true,
        'lastSeen': ServerValue.timestamp,
      });
      // Only mark online on success (and only if still signed in as
      // the same user): a failed write must not wedge _isOnline=true
      // and suppress every retry.
      if (_userId == uid) _isOnline = true;
      log.d('Presence: User $uid is now Online');
    } catch (e, s) {
      log.e('Failed to set presence online', error: e, stackTrace: s);
    }
  }

  Future<void> _setOffline() async {
    if (!_isOnline || _userId == null) return;
    final uid = _userId!;
    try {
      await _database.ref('$_presencePath/$uid').set({
        'isOnline': false,
        'lastSeen': ServerValue.timestamp,
      });
      if (_userId == uid) _isOnline = false;
      log.d('Presence: User $uid is now Offline');
    } catch (e, s) {
      log.e('Failed to set presence offline', error: e, stackTrace: s);
    }
  }

  /// Call when user logs out to cleanup and set offline
  Future<void> signOut() async {
    // Null FIRST and detaching the observer: previously _userId was
    // cleared only after the awaits, so a lifecycle `resumed` during
    // signOut could set the departing user back online.
    final uid = _userId;
    _userId = null;
    _isOnline = false;
    WidgetsBinding.instance.removeObserver(this);

    if (uid == null) return;
    try {
      await _database.ref('$_presencePath/$uid').set({
        'isOnline': false,
        'lastSeen': ServerValue.timestamp,
      });
      // Clear onDisconnect when manually signing out
      await _database.ref('$_presencePath/$uid').onDisconnect().cancel();
      log.i('Presence set to offline on signOut (RTDB)');
    } catch (e, s) {
      log.e('Failed to update presence on signOut', error: e, stackTrace: s);
    }
  }

  /// Dispose resources
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _userId = null;
  }
}
