import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:learnza/service/firebase_service.dart';
import 'package:learnza/service/notification_service.dart';
import 'package:learnza/service/presence_service.dart';

import '../model/users/users_model.dart';
import '../service/local_database_service.dart';
import '../utils/logger.dart';

class AuthProvider extends ChangeNotifier {
  final FirebaseService firebaseService;
  final NotificationService? notificationService;
  final PresenceService? presenceService;

  AuthProvider(
    this.firebaseService, {
    this.notificationService,
    this.presenceService,
  });

  UsersModel? _user;

  UsersModel? get user => _user;

  bool obscure = true;

  bool isLoading = false;

  void toggleObscure() {
    obscure = !obscure;
    notifyListeners();
  }

  void updateLocalUser(UsersModel updatedUser) {
    if (firebaseService.auth.currentUser?.uid != updatedUser.uid) {
      log.w("Attempted to update user with mismatched UID");
      return;
    }
    _user = updatedUser;
    notifyListeners();
  }

  /// Blocks/unblocks [peerId] on the signed-in user's own document and
  /// mirrors the change into the local [_user] only after the write
  /// succeeds (no optimistic flip on offline/denied writes).
  /// `blockedUsers` is not a privileged field under firestore.rules,
  /// so the own-doc partial update is rules-legal. Idempotent:
  /// already-in-desired-state returns without a write.
  Future<void> setUserBlocked(String peerId, {required bool blocked}) async {
    final current = _user;
    if (current == null) {
      throw Exception('User not logged in');
    }
    if (peerId.isEmpty || peerId == current.uid) {
      throw ArgumentError('Cannot block self or empty user id');
    }
    if (current.blockedUsers.contains(peerId) == blocked) return;

    try {
      await firebaseService.database
          .collection('users')
          .doc(current.uid)
          .update({
        'blockedUsers': blocked
            ? FieldValue.arrayUnion([peerId])
            : FieldValue.arrayRemove([peerId]),
      });
      updateLocalUser(current.copyWith(
        blockedUsers: blocked
            ? [...current.blockedUsers, peerId]
            : current.blockedUsers.where((id) => id != peerId).toList(),
      ));
    } catch (e, s) {
      log.e('setUserBlocked failed', error: e, stackTrace: s);
      rethrow;
    }
  }

  Future<void> getUser(String uid) async {
    log.i("Fetching user data for UID: $uid");
    try {
      final userFromCollection = await firebaseService.database
          .collection('users')
          .doc(uid)
          .get();

      if (!userFromCollection.exists) {
        log.w("User document not found in Firestore for UID: $uid");
        throw Exception("User data not found in database.");
      }

      _user = UsersModel.fromJson(
        userFromCollection.data() as Map<String, dynamic>,
      );
      log.i(
        "Successfully fetched user: ${_user?.fullName} | Role: ${_user?.role.name}",
      );
    } catch (e, s) {
      log.e("Failed to get user data for UID: $uid", error: e, stackTrace: s);
      rethrow;
    }
  }

  Future<UsersModel?> login(String email, String password) async {
    log.i("Login attempt");
    bool signedIn = false;
    try {
      isLoading = true;
      notifyListeners();
      final UserCredential userCredential = await firebaseService.auth
          .signInWithEmailAndPassword(email: email, password: password);
      signedIn = true;

      if (userCredential.user == null) {
        throw FirebaseAuthException(
          code: 'USER_NOT_FOUND',
          message: 'Unable to fetch user information.',
        );
      }

      log.i("Firebase Auth successful for UID: ${userCredential.user!.uid}");

      await getUser(userCredential.user!.uid);

      // Initialize presence and notifications. areNotificationsEnabled
      // never throws (fail-open), so this cannot trip the rollback.
      if (_user != null) {
        presenceService?.initialize(_user!.uid);
        if (await LocalDatabaseService.instance.areNotificationsEnabled()) {
          await notificationService?.getAndSaveToken(_user!.uid);
        } else {
          log.i(
            'Notifications disabled on this device; skipping FCM token save',
          );
        }
      }

      return _user;
    } catch (e, s) {
      log.e("Login failed", error: e, stackTrace: s);
      // Auth succeeded but a later step failed: roll back the Firebase
      // session so the next launch does not retry the same failing
      // profile load with a trapped session. Rollback failure must not
      // mask the original error.
      if (signedIn) {
        try {
          await firebaseService.auth.signOut();
          _user = null;
        } catch (se, ss) {
          log.e("Rollback signOut failed", error: se, stackTrace: ss);
        }
      }
      rethrow;
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  Future<void> logout() async {
    log.i("User logging out: ${_user?.email}");

    // Cleanup presence and notification tokens
    if (_user != null) {
      await presenceService?.signOut();
      await notificationService?.removeToken(_user!.uid);
    }

    await firebaseService.auth.signOut();
    _user = null;
    notifyListeners();
    log.i("Logout successful.");
  }

  Future<void> forgotPassword(String email) async {
    if (isLoading) return;
    log.i("Sending password reset email to: $email");
    isLoading = true;
    notifyListeners();
    try {
      await firebaseService.auth.sendPasswordResetEmail(email: email);
      log.i("Password reset email sent successfully.");
    } catch (e, s) {
      log.e("Failed to send password reset email", error: e, stackTrace: s);
      rethrow;
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }
}
