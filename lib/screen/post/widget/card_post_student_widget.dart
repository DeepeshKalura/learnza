// lib/screen/post/widget/card_post_student_widget.dart
import 'dart:developer' as developer show log;

import 'package:animations/animations.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:learnza/providers/auth_provider.dart';
import 'package:learnza/providers/post_provider.dart';
import 'package:learnza/screen/post/edit_post_screen.dart';
import 'package:provider/provider.dart';
import 'package:shadcn_ui/shadcn_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../../model/posts/posts_model.dart';
import '../../../model/users/users_model.dart';
import '../../../utils/post_content_text.dart';
import '../../../utils/resource_util.dart';
import '../../../utils/theme.dart';
import '../../common/widget/custom_image_widget.dart';

class CardPostStudentWidget extends StatelessWidget {
  final PostsModel post;
  final UsersModel user;

  const CardPostStudentWidget({
    super.key,
    required this.post,
    required this.user,
  });

  void _deletePost(BuildContext context) {
    showShadDialog(
      context: context,
      builder: (context) => ShadDialog.alert(
        title: const Text('Delete Post'),
        description: const Text(
          'Are you sure you want to delete this post? This action cannot be undone.',
        ),
        actions: [
          ShadButton.outline(
            child: const Text('Cancel'),
            onPressed: () => context.pop(),
          ),
          ShadButton.destructive(
            child: const Text('Delete'),
            onPressed: () {
              context.read<PostProvider>().deletePost(post.id);
              context.pop();
            },
          ),
        ],
      ),
    );
  }

  void _editPost(BuildContext context) {
    showShadSheet(
      context: context,
      side: ShadSheetSide.bottom,
      builder: (context) => EditPostScreen(post: post),
    );
  }

  void _sharePost(BuildContext context) {
    // Capture the share anchor synchronously, before the delay: this
    // StatelessWidget has no `mounted`, and context must not cross the
    // async gap.
    final box = context.findRenderObject() as RenderBox?;
    final sharePositionOrigin = box != null
        ? box.localToGlobal(Offset.zero) & box.size
        : null;

    // A slight delay to give visual feedback before the share sheet appears
    Future.delayed(const Duration(milliseconds: 100), () {
      final content = plainTextFromPostContent(post.content);
      final String textToShare =
          'Check out this post on e-Shadananda:\n\n*${post.title}*'
          '${content.isEmpty ? '' : '\n\n$content'}';

      SharePlus.instance.share(
        ShareParams(
          text: textToShare,
          title: 'Share Post',
          subject: post.title,
          sharePositionOrigin: sharePositionOrigin,
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: OpenContainer(
        closedBuilder: (context, action) => _buildPostCardTile(context),
        openBuilder: (context, action) => _buildPostDetailPage(context),
        transitionType: ContainerTransitionType.fade,
      ),
    );
  }

  Widget _buildPostCardTile(BuildContext context) {
    // Select only the uid: watch() rebuilt every visible card on ANY
    // AuthProvider notify (loading toggles, profile updates). Likes
    // refresh via the posts stream regardless of this subscription.
    final currentUserUid = context.select<AuthProvider, String?>(
      (a) => a.user?.uid,
    );
    final isAuthor = currentUserUid == post.authorId;
    final isLiked = post.engagementMetrics.likes.contains(currentUserUid);
    // Legacy Delta posts would otherwise show raw JSON in the tile
    // preview; plain posts skip parsing entirely (99% case).
    final previewContent = post.content.trimLeft().startsWith('[')
        ? plainTextFromPostContent(post.content)
        : post.content;

    return ShadCard(
      border: const Border(top: BorderSide(color: primaryColor, width: 4)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.all(12.0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    CustomImageWidget(
                      imageUrl: user.profileImageURL,
                      defaultImageAsset: ResourceUtil.defaultProfileImage,
                      shape: ShapeType.circle,
                      height: 40,
                      width: 40,
                    ),
                    const SizedBox(width: 8),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          user.fullName,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          'Created on ${DateFormat('MMM d, yyyy').format(post.createdAt)}',
                          style: TextStyle(
                            color: Colors.grey[600],
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                Row(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.share_outlined),
                      tooltip: 'Share Post',
                      onPressed: () => _sharePost(context),
                    ),
                    IconButton(
                      icon: Icon(
                        isLiked ? Icons.favorite : Icons.favorite_border,
                        color: isLiked ? Colors.red : Colors.grey,
                      ),
                      onPressed: () {
                        if (currentUserUid != null) {
                          context.read<PostProvider>().toggleLike(
                            post.id,
                            currentUserUid,
                            isCurrentlyLiked: isLiked,
                          );
                        }
                      },
                    ),
                    if (isAuthor)
                      PopupMenuButton<String>(
                        onSelected: (value) {
                          if (value == 'edit') {
                            _editPost(context);
                          } else if (value == 'delete') {
                            _deletePost(context);
                          }
                        },
                        itemBuilder: (BuildContext context) =>
                            <PopupMenuEntry<String>>[
                              const PopupMenuItem<String>(
                                value: 'edit',
                                child: Text('Edit'),
                              ),
                              const PopupMenuItem<String>(
                                value: 'delete',
                                child: Text('Delete'),
                              ),
                            ],
                      ),
                  ],
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  post.title,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  previewContent,
                  style: const TextStyle(fontSize: 16),
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                ),
                if (post.thumbnailUrl != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 12.0),
                    child: Hero(
                      tag: 'post_image_${post.id}',
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: CachedNetworkImage(
                          imageUrl: post.thumbnailUrl!,
                          height: 200,
                          width: double.infinity,
                          fit: BoxFit.cover,
                          placeholder: (context, url) => Container(
                            color: Colors.grey.shade200,
                            child: Center(
                              child: CircularProgressIndicator(
                                color: Colors.blue.shade200,
                              ),
                            ),
                          ),
                          errorWidget: (context, url, error) {
                            developer.log(
                              'Failed to load card image for post ${post.id}: $error',
                            );
                            return Image.network(
                              ResourceUtil.defaultPostImage,
                              height: 200,
                              width: double.infinity,
                              fit: BoxFit.cover,
                            );
                          },
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
      ),
    );
  }

  Widget _buildPostDetailPage(BuildContext context) {
    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            leading: InkWell(
              onTap: () => context.pop(),
              child: const Padding(
                padding: EdgeInsets.all(8.0),
                child: CircleAvatar(
                  backgroundColor: Colors.black54,
                  child: Icon(Icons.arrow_back, color: Colors.white),
                ),
              ),
            ),
            expandedHeight: 300,
            pinned: true,
            flexibleSpace: FlexibleSpaceBar(
              background: Hero(
                tag: 'post_image_${post.id}',
                child: post.thumbnailUrl != null
                    ? CachedNetworkImage(
                        imageUrl: post.thumbnailUrl!,
                        width: double.infinity,
                        fit: BoxFit.cover,
                      )
                    : Container(color: Colors.grey.shade200),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    post.title,
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      CustomImageWidget(
                        imageUrl: user.profileImageURL,
                        defaultImageAsset: ResourceUtil.defaultProfileImage,
                      ),
                      const SizedBox(width: 12),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            user.fullName,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          Text(
                            'Published on ${DateFormat('MMMM d, yyyy').format(post.createdAt)}',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Text(
                    plainTextFromPostContent(post.content),
                    style: Theme.of(context).textTheme.bodyLarge,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
