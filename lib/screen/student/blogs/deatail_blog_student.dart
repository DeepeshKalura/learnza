import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';

import '../../../model/posts/posts_model.dart';
import '../../../model/users/users_model.dart';

class DetailBlogStudentScreen extends StatefulWidget {
  const DetailBlogStudentScreen({super.key, required this.post, this.author});
  final PostsModel post;

  /// Resolved author when known (fetch-by-id route); falls back to the
  /// raw authorId UID in the header when null (extra-object path).
  final UsersModel? author;

  @override
  State<DetailBlogStudentScreen> createState() =>
      _DetailBlogStudentScreenState();
}

class _DetailBlogStudentScreenState extends State<DetailBlogStudentScreen> {
  late QuillController _controller;
  final _fabKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _initQuillController();
  }

  void _initQuillController() {
    try {
      // Parse the content from string to Delta
      final contentJson = jsonDecode(widget.post.content);
      final document = Document.fromJson(contentJson);
      _controller = QuillController(
        document: document,
        selection: const TextSelection.collapsed(offset: 0),
      );
    } catch (e) {
      // Fallback if parsing fails. Current posts store plain text
      // (only legacy posts are Delta JSON); render it instead of a
      // blank document. Whitespace-only keeps the empty basic doc.
      final raw = widget.post.content;
      if (raw.trim().isEmpty) {
        _controller = QuillController.basic();
      } else {
        _controller = QuillController(
          document: Document()..insert(0, raw),
          selection: const TextSelection.collapsed(offset: 0),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: CustomScrollView(
        slivers: [
          // Custom App Bar
          SliverAppBar(
            expandedHeight: 120,
            floating: true,
            pinned: true,
            elevation: 0,
            backgroundColor: Theme.of(context).scaffoldBackgroundColor,
            leading: IconButton(
              icon: const Icon(Icons.arrow_back),
              onPressed: () => Navigator.pop(context),
            ),
            flexibleSpace: FlexibleSpaceBar(
              background: Container(
                padding: const EdgeInsets.only(left: 16, right: 16, bottom: 16),
                alignment: Alignment.bottomLeft,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.post.title,
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        const CircleAvatar(
                          radius: 12,
                          child: Icon(Icons.person, size: 16),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          widget.author?.fullName ?? widget.post.authorId,
                          style: TextStyle(
                            color: Colors.grey[600],
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(width: 16),
                        Icon(
                          Icons.access_time,
                          size: 16,
                          color: Colors.grey[600],
                        ),
                        const SizedBox(width: 4),
                        Text(
                          DateFormat('MMM d, yyyy').format(
                            DateTime.parse(widget.post.createdAt.toString()),
                          ),
                          style: TextStyle(
                            color: Colors.grey[600],
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),

          // Blog Content
          SliverPadding(
            padding: const EdgeInsets.all(16),
            sliver: SliverToBoxAdapter(
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(8),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.grey.withValues(alpha: 0.1),
                      spreadRadius: 1,
                      blurRadius: 5,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: QuillEditor.basic(
                    controller: _controller,
                    config: QuillEditorConfig(
                      checkBoxReadOnly: true,
                      showCursor: false,
                      padding: EdgeInsets.all(16),
                    ),
                  ),
                ),
              ),
            ),
          ),

          // Bottom Padding
          const SliverPadding(padding: EdgeInsets.only(bottom: 32)),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        key: _fabKey,
        tooltip: 'Share Post',
        onPressed: _sharePost,
        child: const Icon(Icons.share),
      ),
    );
  }

  /// Plain-text body for sharing. Current posts are plain text (the
  /// Quill parser above falls back to an empty doc for them); legacy
  /// Delta posts parse into real text via the controller. Raw
  /// content is never shared when it looks like Delta JSON.
  String _shareableContent() {
    final parsed = _controller.document.toPlainText().trim();
    if (parsed.isNotEmpty) return parsed;
    final raw = widget.post.content.trim();
    if (raw.startsWith('[') || raw.startsWith('{')) return '';
    return raw;
  }

  void _sharePost() {
    final box = _fabKey.currentContext?.findRenderObject() as RenderBox?;
    final sharePositionOrigin =
        box != null ? box.localToGlobal(Offset.zero) & box.size : null;
    final content = _shareableContent();
    final authorName = widget.author?.fullName;
    final textToShare = [
      'Check out this post on e-Shadananda:',
      '',
      '*${widget.post.title}*',
      if (authorName != null) '',
      if (authorName != null) 'by $authorName',
      if (content.isNotEmpty) '',
      if (content.isNotEmpty) content,
    ].join('\n');

    SharePlus.instance.share(
      ShareParams(
        text: textToShare,
        title: 'Share Post',
        subject: widget.post.title,
        sharePositionOrigin: sharePositionOrigin,
      ),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }
}
