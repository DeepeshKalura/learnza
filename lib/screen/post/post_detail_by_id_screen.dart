import 'package:flutter/material.dart';
import 'package:learnza/locator/injector.dart' as di;

import '../../model/app_enums.dart';
import '../../model/posts/posts_model.dart';
import '../../model/users/users_model.dart';
import '../../providers/model/post_provider.dart' as model_post_provider;
import '../../providers/model/users_provider.dart' as model_users_provider;
import '../../utils/logger.dart';
import '../student/blogs/deatail_blog_student.dart';

/// Post detail addressed by id (route `/student/post/:postId`), for
/// URL/refresh/deep-link entry where no post object is carried in
/// navigation extra. Mirrors the batch-13 messenger fetch-by-id
/// fallback: fetch post + author, spinner while waiting, unavailable
/// scaffold when missing. Normal in-app taps still use the feed's
/// OpenContainer detail (card tap rewiring is a deferred follow-up).
class PostDetailByIdScreen extends StatefulWidget {
  const PostDetailByIdScreen({super.key, required this.postId});

  final String postId;

  @override
  State<PostDetailByIdScreen> createState() => _PostDetailByIdScreenState();
}

class _PostDetailByIdScreenState extends State<PostDetailByIdScreen> {
  late final Future<({PostsModel post, UsersModel author})?> _future;

  @override
  void initState() {
    super.initState();
    _future = _fetchPostAndAuthor();
  }

  Future<({PostsModel post, UsersModel author})?> _fetchPostAndAuthor() async {
    try {
      final post = await di.injector
          .get<model_post_provider.PostProvider>()
          .getPostById(widget.postId);
      if (post == null) return null;
      final author =
          await di.injector
              .get<model_users_provider.UsersProvider>()
              .getUserById(post.authorId) ??
          UsersModel(
            role: UserRole.student,
            uid: post.authorId,
            email: '',
            fullName: 'Unknown user',
            createdAt: post.createdAt,
          );
      return (post: post, author: author);
    } catch (e, s) {
      log.e('Failed to fetch post by id', error: e, stackTrace: s);
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<({PostsModel post, UsersModel author})?>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        final result = snapshot.data;
        if (result == null) {
          return Scaffold(
            appBar: AppBar(
              leading: IconButton(
                icon: const Icon(Icons.arrow_back),
                tooltip: 'Back',
                onPressed: () => Navigator.pop(context),
              ),
            ),
            body: const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'This post is no longer available. Open it from the feed.',
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          );
        }
        return DetailBlogStudentScreen(
          post: result.post,
          author: result.author,
        );
      },
    );
  }
}
