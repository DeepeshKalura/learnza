import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';

import '../utils/logger.dart';

/// Service for managing user presence with debounced Firestore updates.
/// Reduces write costs by batching updates (max 1 write per minute per user).
class PresenceService with WidgetsBindingObserver {
  final FirebaseFirestore _firestore;
  final Duration _debounceInterval;

  Timer? _debounceTimer;
  String? _userId;
  bool _isOnline = false;
  bool _pendingUpdate = false;
  DateTime? _lastUpdateTime;

  PresenceService({
    FirebaseFirestore? firestore,
    Duration? debounceInterval,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _debounceInterval = debounceInterval ?? const Duration(seconds: 60);

  /// Initialize presence tracking for a user
  void initialize(String userId) {
    _userId = userId;
    WidgetsBinding.instance.addObserver(this);

    // Set initial online status
    _setOnline();

    log.i('PresenceService initialized for user: $userId');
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
    if (_isOnline) return;
    _isOnline = true;
    _scheduleUpdate();
  }

  void _setOffline() {
    if (!_isOnline) return;
    _isOnline = false;
    // Immediate update for offline to ensure accuracy
    _updatePresenceNow();
  }

  void _scheduleUpdate() {
    if (_pendingUpdate) return;

    // Check if we need to debounce
    if (_lastUpdateTime != null) {
      final timeSinceLastUpdate = DateTime.now().difference(_lastUpdateTime!);
      if (timeSinceLastUpdate < _debounceInterval) {
        // Schedule for later
        _pendingUpdate = true;
        final remainingTime = _debounceInterval - timeSinceLastUpdate;
        _debounceTimer?.cancel();
        _debounceTimer = Timer(remainingTime, () {
          _pendingUpdate = false;
          _updatePresenceNow();
        });
        return;
      }
    }

    // No debounce needed, update immediately
    _updatePresenceNow();
  }

  Future<void> _updatePresenceNow() async {
    if (_userId == null) return;

    try {
      final now = DateTime.now();
      final formattedLastSeen = DateFormat('yyyy-MM-dd HH:mm').format(now);

      await _firestore.collection('users').doc(_userId).update({
        'isOnline': _isOnline,
        'lastSeen': formattedLastSeen,
      });

      _lastUpdateTime = now;
      log.d(
          'Presence updated: isOnline=$_isOnline, lastSeen=$formattedLastSeen');
    } catch (e) {
      log.e('Failed to update presence', error: e);
    }
  }

  /// Call when user logs out to cleanup and set offline
  Future<void> signOut() async {
    _isOnline = false;
    _debounceTimer?.cancel();
    _pendingUpdate = false;

    if (_userId != null) {
      try {
        final formattedLastSeen =
            DateFormat('yyyy-MM-dd HH:mm').format(DateTime.now());
        await _firestore.collection('users').doc(_userId).update({
          'isOnline': false,
          'lastSeen': formattedLastSeen,
        });
        log.i('Presence set to offline on signOut');
      } catch (e) {
        log.e('Failed to update presence on signOut', error: e);
      }
    }

    _userId = null;
  }

  /// Dispose resources
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _debounceTimer?.cancel();
  }
}
