import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../interface/messenger_interface.dart';
import '../../locator/injector.dart' as di;
import '../../providers/auth_provider.dart';
import '../../providers/model/groups_provider.dart' as model_groups_provider;
import '../../providers/model/users_provider.dart' as model_users_provider;
import '../../providers/state/messanger/chat_state_provider.dart';
import '../../router/app_urls.dart';
import '../../utils/image_utils.dart';
import '../../utils/logger.dart';
import '../../utils/resource_util.dart';
import 'widget/input_message_widget.dart';
import 'widget/message_bubble_group_widget.dart';

class ConsumerMessengerScreen extends StatefulWidget {
  const ConsumerMessengerScreen({
    super.key,
    required this.conversationId,
    this.isGroup = false,
    this.interface,
  });

  final String conversationId;

  /// Hint for the fetch-by-id fallback only; when [interface] is
  /// present, its own type is authoritative.
  final bool isGroup;

  /// Present on the normal in-app navigation path (extra object). Null
  /// only when opened without extra (refresh/deep-link/restore): the
  /// header is then fetched by [conversationId] (see _fetchInterface).
  final MessengerInterface? interface;

  @override
  State<ConsumerMessengerScreen> createState() =>
      _ConsumerMessengerScreenState();
}

class _ConsumerMessengerScreenState extends State<ConsumerMessengerScreen> {
  Future<MessengerInterface?>? _interfaceFuture;

  @override
  void initState() {
    super.initState();
    if (widget.interface == null) {
      _interfaceFuture = _fetchInterface();
    }
  }

  Future<MessengerInterface?> _fetchInterface() async {
    try {
      if (widget.isGroup) {
        final group = await di.injector
            .get<model_groups_provider.GroupsProvider>()
            .getGroupById(widget.conversationId);
        if (group != null) return MessengerInterface(group);
        final user = await di.injector
            .get<model_users_provider.UsersProvider>()
            .getUserById(widget.conversationId);
        return user == null ? null : MessengerInterface(user);
      }
      final user = await di.injector
          .get<model_users_provider.UsersProvider>()
          .getUserById(widget.conversationId);
      if (user != null) return MessengerInterface(user);
      final group = await di.injector
          .get<model_groups_provider.GroupsProvider>()
          .getGroupById(widget.conversationId);
      return group == null ? null : MessengerInterface(group);
    } catch (e, s) {
      log.e('Failed to fetch conversation header', error: e, stackTrace: s);
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final resolved = widget.interface;
    if (resolved != null) return _buildChat(context, resolved);

    return FutureBuilder<MessengerInterface?>(
      future: _interfaceFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        final fetched = snapshot.data;
        if (fetched == null) {
          return Scaffold(
            appBar: AppBar(
              leading: IconButton(
                icon: const Icon(Icons.arrow_back),
                tooltip: 'Back',
                onPressed: () => context.pop(),
              ),
            ),
            body: const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'This conversation is no longer available.',
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          );
        }
        return _buildChat(context, fetched);
      },
    );
  }

  Widget _buildChat(BuildContext context, MessengerInterface interface) {
    // Create and provide the ChatStateProvider specifically for this chat screen.
    // It will be disposed automatically when the screen is closed.
    return ChangeNotifierProvider(
      create: (_) => ChatStateProvider(
        conversationId: widget.conversationId,
        isGroupChat: interface.isGroup,
      ),
      child: Scaffold(
        // Use a Consumer to get the context that has the ChatStateProvider.
        body: Consumer<ChatStateProvider>(
          builder: (context, chatProvider, _) {
            // Rebuild on own-user changes (e.g. blockedUsers flip after
            // setUserBlocked) so the input gate below re-evaluates.
            context.watch<AuthProvider>();
            return Column(
              children: [
                _buildCustomAppBar(context, interface),
                Expanded(child: _buildMessagesList(context, chatProvider)),
                _buildMessageInput(context, interface),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildCustomAppBar(
    BuildContext context,
    MessengerInterface interface,
  ) {
    return AppBar(
      leading: IconButton(
        icon: const Icon(Icons.arrow_back),
        tooltip: 'Back',
        onPressed: () => context.pop(),
      ),
      title: GestureDetector(
        onTap: () {
          if (interface.isGroup) {
            context.pushNamed(
              AppUrls.groupDetailStudentScreen,
              extra: {'group': interface.source},
            );
          } else {
            context.pushNamed(
              AppUrls.userProfileScreen,
              extra: {'user': interface.source},
            );
          }
        },
        child: Hero(
          tag: interface.heroTag,
          child: Row(
            children: [
              CircleAvatar(
                child: ImageUtils.load(
                  urlOrAsset: interface.imageUrl,
                  defaultAsset: ResourceUtil.defaultProfileImage,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      interface.name,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (!interface.isGroup) ...[
                      const SizedBox(height: 3),
                      Row(
                        children: [
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: interface.isOnline
                                  ? Colors.green
                                  : Colors.grey,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 5),
                          Text(
                            interface.isOnline
                                ? "Online"
                                : (interface.lastSeen != null
                                      ? "Last seen ${interface.lastSeen}"
                                      : "Offline"),
                            style: const TextStyle(fontSize: 12),
                          ),
                        ],
                      ),
                    ] else ...[
                      const SizedBox(height: 3),
                      Text(
                        "Tap for group info",
                        style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        if (!interface.isGroup)
          IconButton(
            icon: const Icon(Icons.more_vert),
            tooltip: 'More options',
            onPressed: () {
              _showUserOptions(context, interface);
            },
          ),
      ],
    );
  }

  void _showUserOptions(BuildContext context, MessengerInterface interface) {
    if (interface.isGroup) return;

    showModalBottomSheet(
      context: context,
      builder: (context) {
        final authProvider = Provider.of<AuthProvider>(context, listen: false);
        // MY block list (peer id), not peer-blocked-me: the old
        // interface.isUserBlocked(myUid) checked the peer's doc.
        final bool isBlocked =
            authProvider.user?.blockedUsers.contains(interface.id) ?? false;
        var inFlight = false;

        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.person),
                title: const Text('View Profile'),
                onTap: () {
                  context.pop();
                  context.pushNamed(
                    AppUrls.userProfileScreen,
                    extra: {'user': interface.source},
                  );
                },
              ),
              ListTile(
                leading: Icon(isBlocked ? Icons.person_add : Icons.block),
                title: Text(isBlocked ? 'Unblock User' : 'Block User'),
                onTap: () async {
                  if (inFlight) return;
                  inFlight = true;
                  // Capture before await/pop: sheet context dies on pop.
                  final messenger = ScaffoldMessenger.of(context);
                  try {
                    await authProvider.setUserBlocked(
                      interface.id,
                      blocked: !isBlocked,
                    );
                  } catch (e) {
                    log.e('Block toggle failed', error: e);
                    if (!context.mounted) return;
                    context.pop();
                    messenger.showSnackBar(
                      const SnackBar(
                        content:
                            Text('Failed to update block. Please try again.'),
                      ),
                    );
                    return;
                  }
                  // If the sheet was dismissed during the await, popping
                  // here would pop the chat screen itself.
                  if (!context.mounted) return;
                  context.pop();
                },
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildMessagesList(BuildContext context, ChatStateProvider provider) {
    if (provider.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (provider.messages.isEmpty) {
      return const Center(
        child: Text(
          'No messages yet. Start a conversation!',
          style: TextStyle(color: Colors.grey),
        ),
      );
    }

    return ListView.builder(
      controller: provider.scrollController,
      reverse: true, // This is key for chat UIs
      itemCount: provider.messages.length + (provider.isLoadingMore ? 1 : 0),
      itemBuilder: (context, index) {
        // If we are at the end of the list (which is the top of the chat because it's reversed)
        // and still loading more, show a spinner.
        if (index == provider.messages.length) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(16.0),
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          );
        }

        final message = provider.messages[index];
        final currentUserId = context.read<AuthProvider>().user?.uid;
        return MessageBubbleGroupWidget(
          message: message,
          isCurrentUser: message.senderId == currentUserId,
        );
      },
    );
  }

  Widget _buildMessageInput(
    BuildContext context,
    MessengerInterface interface,
  ) {
    final authUser = context.read<AuthProvider>().user;
    final currentUserId = authUser?.uid ?? "";

    final iBlockedPeer = !interface.isGroup &&
        (authUser?.blockedUsers.contains(interface.id) ?? false);
    final peerBlockedMe =
        !interface.isGroup && interface.hasBlockedUser(currentUserId);
    if (iBlockedPeer || peerBlockedMe) {
      return Container(
        padding: const EdgeInsets.all(16),
        color: Colors.grey[200],
        child: const Center(
          child: Text(
            "You can't send messages to this user",
            style: TextStyle(color: Colors.grey),
          ),
        ),
      );
    }

    return InputMessageWidget(
      currentUserId: currentUserId,
      isGroup: interface.isGroup,
    );
  }
}
