import 'dart:developer' as developer;

import 'package:flutter/material.dart';

import '../../auth_provider.dart';

class SettingsStateProvider extends ChangeNotifier {
  var isLoading = false;

  /// Routes through [AuthProvider.logout] — the canonical path that
  /// clears the in-memory user, signs out presence, and removes the
  /// FCM token. Errors are rethrown so callers can surface them instead
  /// of navigating away after a silent half-logout.
  Future<void> logout(AuthProvider authProvider) async {
    isLoading = true;
    notifyListeners();
    try {
      await authProvider.logout();
    } catch (e, s) {
      developer.log("setting logout", error: e, stackTrace: s);
      rethrow;
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }
}
