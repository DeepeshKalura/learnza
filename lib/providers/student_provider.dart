import 'dart:developer' as developer;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:universal_io/io.dart';

import '../model/users/users_model.dart';
import '../service/firebase_service.dart';

class StudentProvider extends ChangeNotifier {
  final FirebaseService firebaseService;

  StudentProvider({required this.firebaseService});

  List<UsersModel> _students = [];
  final bool _isLoading = false;
  String? _error;

  List<UsersModel> get students => _students;
  bool get isLoading => _isLoading;
  String? get error => _error;

  DocumentSnapshot? lastDoc;

  Stream<List<UsersModel>> getStudentsWithPagination({
    required int limit,
    DocumentSnapshot? startAfter,
    String? departmentId,
  }) async* {
    try {
      Query query = firebaseService.database
          .collection("users")
          .where('role', isEqualTo: 'student')
          .orderBy('createdAt', descending: true)
          .limit(limit);

      if (departmentId != null) {
        query = query.where('departmentId', isEqualTo: departmentId);
      }

      if (startAfter != null) {
        query = query.startAfterDocument(startAfter);
      }

      final snapshots = query.snapshots();

      await for (final snapshot in snapshots) {
        if (snapshot.docs.isNotEmpty) {
          _students = snapshot.docs
              .map(
                (doc) =>
                    UsersModel.fromJson(doc.data() as Map<String, dynamic>),
              )
              .toList();

          lastDoc = snapshot.docs.last;
        } else {
          lastDoc = null;
        }

        yield _students;
      }
    } catch (e, s) {
      developer.log('Error fetching students', error: e, stackTrace: s);
      _error = e.toString();
      yield [];
    }
  }

  /// Persists editable profile fields. When [profileImage] is given it
  /// is uploaded first (same putFile pattern as post thumbnails) and
  /// its URL folded into the returned model. Writes a partial update
  /// of only the editable fields - never role/uid/moderation fields
  /// (batch-5 firestore.rules deny client changes to those).
  Future<UsersModel> updateStudent({
    required UsersModel updatedStudent,
    File? profileImage,
  }) async {
    try {
      var saved = updatedStudent;
      if (profileImage != null) {
        final fileName = profileImage.path.split('/').last;
        final storageRef = firebaseService.storage.ref(
          'users/${updatedStudent.uid}/profile/$fileName',
        );
        final snapShot = await storageRef.putFile(profileImage);
        final imageUrl = await snapShot.ref.getDownloadURL();
        saved = saved.copyWith(profileImageURL: imageUrl);
      }

      final partialUpdate = <String, dynamic>{
        if (saved.phoneNumber != null) 'phoneNumber': saved.phoneNumber,
        if (saved.address != null) 'address': saved.address,
        if (saved.fatherName != null) 'fatherName': saved.fatherName,
        if (saved.motherName != null) 'motherName': saved.motherName,
        if (saved.profileImageURL != null)
          'profileImageURL': saved.profileImageURL,
      };

      await firebaseService.database
          .collection('users')
          .doc(saved.uid)
          .update(partialUpdate);
      notifyListeners();
      return saved;
    } catch (e, s) {
      developer.log('Student Update Error', error: e, stackTrace: s);
      _error = e.toString();
      rethrow;
    }
  }

  Future<void> deleteStudent(String studentId) async {
    try {
      await firebaseService.database
          .collection("users")
          .doc(studentId)
          .delete();
      _students.removeWhere((s) => s.uid == studentId);
      notifyListeners();
    } catch (e, s) {
      developer.log('Student Deletion Error', error: e, stackTrace: s);
      _error = e.toString();
      rethrow;
    }
  }

  // making a search consumer
}
