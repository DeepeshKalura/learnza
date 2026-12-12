import 'dart:developer' as developer;

import 'package:flutter/material.dart';

import '../../../locator/injector.dart' as di;
import '../../../model/users/users_model.dart';
import '../../../service/cloud_functions_service.dart';
import '../../model/users_provider.dart';

class AdminStateProvider extends ChangeNotifier {
  var isLoading = false;

  var createNewUserLoading = false;
  List<UsersModel> user = [];
  String selectedRole = 'student';

  String get getSelectedRole => selectedRole;

  void setSelectedRole(String role) {
    selectedRole = role;
    notifyListeners();
  }

  Future<void> getAllUser() async {
    isLoading = true;
    notifyListeners();
    try {
      user = await di.injector.get<UsersProvider>().getAllUser();
    } catch (e, s) {
      developer.log('getAllUser', error: e, stackTrace: s);
      rethrow;
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  Future<void> createNewUser({
    required String email,
    required String role,
    required String fullName,
  }) async {
    createNewUserLoading = true;
    notifyListeners();
    try {
      final result =
          await di.injector.get<CloudFunctionsService>().createUserByAdmin(
                email: email,
                role: role,
                fullName: fullName,
              );
      // createUserByAdmin never throws (returns success:false maps):
      // surface failures instead of silently popping as if saved.
      // (Flagged for owner review in PR - error text may include the
      // raw HTTP body on CF errors.)
      if (result['success'] != true) {
        throw Exception(result['error']?.toString() ?? 'Failed to create user');
      }
      user = await di.injector.get<UsersProvider>().getAllUser();
    } catch (e, s) {
      developer.log('createNewUser', error: e, stackTrace: s);
      rethrow;
    } finally {
      createNewUserLoading = false;
      notifyListeners();
    }
  }
}
