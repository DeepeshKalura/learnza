import 'dart:developer' as developer;

import 'package:cloud_firestore/cloud_firestore.dart';

import '../../model/app_enums.dart';
import '../../model/posts/posts_model.dart';
import '../../model/users/users_model.dart';
import '../../service/firebase_service.dart';

class PostProvider {
  final FirebaseService firebaseService;

  PostProvider({required this.firebaseService});

  QueryDocumentSnapshot<Map<String, dynamic>>? lastVisible;

  Future<Map<PostsModel, UsersModel>> getPosts({int limit = 25}) async {
    try {
      final Query<Map<String, dynamic>> postsQuery = _getPostsQuery(limit);

      final QuerySnapshot<Map<String, dynamic>> postSnapshots =
          await postsQuery.get();

      if (postSnapshots.docs.isEmpty) {
        developer.log('No posts found');
        return {};
      }

      lastVisible = postSnapshots.docs.last;

      final List<PostsModel> posts = postSnapshots.docs.map((doc) {
        return PostsModel.fromJson(doc.data());
      }).toList();

      developer.log('Posts: $posts');

      final List<String> uniqueUserIds =
          posts.map((post) => post.authorId).toSet().toList();

      final Map<String, UsersModel> usersByIdMap =
          await _fetchUsersByIds(uniqueUserIds);

      final Map<PostsModel, UsersModel> postsWithUsers = {};
      for (final post in posts) {
        final user = usersByIdMap[post.authorId];
        if (user != null) {
          postsWithUsers[post] = user;
        } else {
          developer.log('Warning: User not found for post ${post.id}');
          postsWithUsers[post] = UsersModel(
            role: UserRole.student,
            uid: post.authorId,
            email: '',
            fullName: 'Unknown user',
            createdAt: post.createdAt,
          );
        }
      }

      return postsWithUsers;
    } catch (e, stackTrace) {
      developer.log(
        'Error fetching posts and users',
        error: e,
        stackTrace: stackTrace,
      );
      rethrow;
    }
  }

  Query<Map<String, dynamic>> _getPostsQuery(int limit) {
    final baseQuery = firebaseService.database
        .collection('posts')
        .orderBy('createdAt', descending: true)
        .limit(limit);

    return lastVisible != null
        ? baseQuery.startAfterDocument(lastVisible!)
        : baseQuery;
  }

  Future<Map<String, UsersModel>> _fetchUsersByIds(List<String> userIds) async {
    try {
      // Batch get all users
      final userDocs = await Future.wait(userIds.map((userId) =>
          firebaseService.database.collection('users').doc(userId).get()));

      return Map.fromEntries(
        userDocs.where((doc) => doc.exists && doc.data() != null).map(
              (doc) => MapEntry(
                doc.id,
                UsersModel.fromJson(
                  {
                    ...doc.data()!,
                    'id': doc.id,
                  },
                ),
              ),
            ),
      );
    } catch (e, s) {
      developer.log(
        'Error fetching users',
        error: e,
        stackTrace: s,
      );
      rethrow;
    }
  }

  /// Single post by document id. Null when missing; errors are logged
  /// and also return null. Used by the /student/post/:postId route.
  Future<PostsModel?> getPostById(String postId) async {
    try {
      final doc =
          await firebaseService.database.collection('posts').doc(postId).get();
      if (!doc.exists || doc.data() == null) return null;
      return PostsModel.fromJson(doc.data()!);
    } catch (e, s) {
      developer.log('Error fetching post by id', error: e, stackTrace: s);
      return null;
    }
  }

  void resetPagination() {
    lastVisible = null;
  }
}
