// import 'package:cloud_firestore/cloud_firestore.dart';
import 'dart:async';
import 'dart:developer' as developer;
import 'dart:developer';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:image_picker/image_picker.dart';
import 'package:sentry_flutter/sentry_flutter.dart';

import '../../model/groups/groups_model.dart';
import '../../service/firebase_service.dart';

class GroupsProvider {
  final FirebaseService firebaseService;

  GroupsProvider({required this.firebaseService});

  // CRUD Operations

  Future<List<GroupsModel>> getGroups({
    int limit = 10,
    DocumentSnapshot? startAfter,
  }) async {
    try {
      // final userId = firebaseService.auth.currentUser!.uid;
      // TODO: Please add the spearte group for the user
      Query query = firebaseService.database
          .collection("groups")
          .orderBy("name", descending: false)
          .limit(limit);

      if (startAfter != null) {
        query = query.startAfterDocument(startAfter);
      }

      return await query.get().then((value) {
        List<GroupsModel> groups = [];
        if (value.docs.isNotEmpty) {
          for (var element in value.docs) {
            developer.log('elemenbt ${element.data()}');
            groups.add(
              GroupsModel.fromJson(element.data() as Map<String, dynamic>),
            );
          }
        }
        developer.log('Groups: $groups');
        return groups;
      });
    } catch (e, s) {
      developer.log(e.toString(), error: e, stackTrace: s);
      rethrow;
    }
  }

  Future<void> createGroups({required GroupsModel groupsModel}) async {
    try {
      final Map<String, dynamic> groupJson = {
        'id': groupsModel.id,
        'name': groupsModel.name,
        'nameLower': groupsModel.nameLower,
        'description': groupsModel.description,
        'imageUrl': groupsModel.imageUrl,
        'coverImageUrl': groupsModel.coverImageUrl,
        'members': groupsModel.members
            .map(
              (member) => {
                'id': member.id,
                'role': member.role.name, // Custom serialization for enum
              },
            )
            .toList(),
        // Denormalized uid list for future member-scoped rules
        // (request.auth.uid in resource.data.memberIds). Prep only:
        // no rules change yet; backfill script fills existing groups.
        'memberIds': groupsModel.members.map((member) => member.id).toList(),
        'createdAt': groupsModel.createdAt.toIso8601String(),
        'updatedAt': groupsModel.updatedAt.toIso8601String(),
        'privacy': groupsModel.privacy.name, // Custom serialization for enum
        'pendingInvites': groupsModel.pendingInvites,
      };
      await firebaseService.database
          .collection("groups")
          .doc(groupsModel.id)
          .set(groupJson);
    } catch (e, s) {
      developer.log('Error creating groups', error: e, stackTrace: s);
      // Capture at origin only: the caller chain ends in a UI toast,
      // so the zone guard never sees this. Do not also capture in
      // GroupsStateProvider (would double-report).
      unawaited(Sentry.captureException(e, stackTrace: s));
      rethrow;
    }
  }

  Future<void> updateGroups({required GroupsModel groupsModel}) async {
    try {
      await firebaseService.database
          .collection("groups")
          .doc(groupsModel.id)
          .update({
            ...groupsModel.toJson(),
            'nameLower': groupsModel.nameLower,
            'memberIds': groupsModel.members
                .map((member) => member.id)
                .toList(),
          });
    } catch (e, s) {
      developer.log('Error updating groups', error: e, stackTrace: s);
    }
  }

  /// Single group by document id (mirrors the documentId batch fetch
  /// in message_provider). Null when missing; errors throw. Used by
  /// the messenger route fetch-by-id fallback.
  Future<GroupsModel?> getGroupById(String groupId) async {
    final doc = await firebaseService.database
        .collection('groups')
        .doc(groupId)
        .get();
    if (!doc.exists || doc.data() == null) return null;
    return GroupsModel.fromJson(doc.data()!);
  }

  Future<void> deleteGroups({required String id}) async {
    try {
      await firebaseService.database.collection("groups").doc(id).delete();
    } catch (e, s) {
      developer.log('Error deleting groups', error: e, stackTrace: s);
    }
  }

  Future<String> uploadGroupImage(XFile imageFile, String groupId) async {
    try {
      var storageRef = firebaseService.storage.ref().child(
        'group_images/$groupId/${DateTime.now().millisecondsSinceEpoch}',
      );

      await storageRef.putFile(File(imageFile.path));
      return await storageRef.getDownloadURL();
    } catch (e, s) {
      developer.log('Error uploading group image', error: e, stackTrace: s);
      unawaited(Sentry.captureException(e, stackTrace: s));
      rethrow;
    }
  }

  Future<List<GroupsModel>> searchGroupsByName(
    String query, {
    int limit = 20,
  }) async {
    if (query.isEmpty) return [];

    query = query.toLowerCase().trim();
    if (query.isEmpty) return [];

    try {
      // Prefix search on the dual-written lowercase field (mirrors
      // books' bookTitleLower search). Groups created before this
      // field existed have no nameLower and miss here, so an empty
      // prefix result falls back to the legacy fetch-all contains()
      // filter below - remove the fallback once the owner has run
      // backend/backfill_group_name_lower.py and confirmed counts.
      final snapshot = await firebaseService.database
          .collection('groups')
          .orderBy('nameLower')
          .startAt([query])
          .endAt(['$query\uf8ff'])
          .limit(limit)
          .get();

      final prefixResults = snapshot.docs
          .map((doc) => GroupsModel.fromJson(doc.data()))
          .toList();
      if (prefixResults.isNotEmpty) return prefixResults;

      final allGroups = await _fetchAllGroups();
      return allGroups
          .where((group) => group.name.toLowerCase().contains(query))
          .take(limit)
          .toList();
    } catch (e) {
      log('Error searching groups: $e');
      return [];
    }
  }

  Future<List<GroupsModel>> _fetchAllGroups() async {
    final snapshot = await firebaseService.database
        .collection('groups')
        .limit(100)
        .get();

    final groups = snapshot.docs
        .map((doc) => GroupsModel.fromJson(doc.data()))
        .toList();

    return groups;
  }
}
