import 'dart:developer' as developer;

import '../../model/posts/posts_model.dart';
import '../../service/firebase_service.dart';

class PostProvider {
  final FirebaseService firebaseService;

  PostProvider({required this.firebaseService});

  /// Single post by document id. Null when missing; errors are logged
  /// and also return null. Used by the /student/post/:postId route.
  Future<PostsModel?> getPostById(String postId) async {
    try {
      final doc = await firebaseService.database
          .collection('posts')
          .doc(postId)
          .get();
      if (!doc.exists || doc.data() == null) return null;
      return PostsModel.fromJson(doc.data()!);
    } catch (e, s) {
      developer.log('Error fetching post by id', error: e, stackTrace: s);
      return null;
    }
  }
}
