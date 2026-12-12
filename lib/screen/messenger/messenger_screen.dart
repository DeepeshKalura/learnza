import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:learnza/screen/messenger/widget/messanger_list_widget.dart';
import 'package:provider/provider.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../../providers/state/messanger/messanger_state_provider.dart';
import '../../router/app_urls.dart';
import '../common/widget/drawer_widget.dart';
import 'error/groups_error_widget.dart';

class MessengerScreen extends StatefulWidget {
  const MessengerScreen({super.key});

  @override
  State<MessengerScreen> createState() => _MessengerScreenState();
}

class _MessengerScreenState extends State<MessengerScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<MessengerStateProvider>().fetchChatList();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      drawer: const DrawerWidget(currentIndex: 2),
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            pinned: true,
            snap: true,
            floating: true,
            title: const Text("Messenger"),
            actions: [
              IconButton(
                tooltip: 'Search',
                icon: const Icon(LucideIcons.search),
                onPressed: () {
                  context.pushNamed(AppUrls.searchMessengerScreen);
                },
              ),
              const SizedBox(width: 10),
              // This FutureBuilder can be simplified if needed, but it works
              Consumer<MessengerStateProvider>(
                builder: (context, provider, _) {
                  return FutureBuilder(
                    future: provider.hasPermissionToCreateGroups(),
                    builder: (context, asyncSnapshot) {
                      if (asyncSnapshot.connectionState ==
                              ConnectionState.done &&
                          asyncSnapshot.data == true) {
                        return ShadIconButton(
                          icon: const Icon(Icons.add, size: 20),
                          // The create-group dialog lives on the groups
                          // screen (its form/avatar state is owned there);
                          // pushNamed keeps Messenger state on the stack
                          // so back returns to this tab.
                          onPressed: () => context.pushNamed(
                            AppUrls.groupsStudentScreen,
                          ),
                        );
                      }
                      return const SizedBox.shrink();
                    },
                  );
                },
              ),
            ],
          ),
          SliverFillRemaining(
            child: Consumer<MessengerStateProvider>(
              builder: (context, provider, child) {
                if (provider.isChatListLoading) {
                  return const Center(child: CircularProgressIndicator());
                }

                if (provider.chatListError != null) {
                  return GroupsErrorWidget(
                    error: provider.chatListError!,
                    onRetry: () => provider.fetchChatList(),
                  );
                }

                if (provider.chatList.isEmpty) {
                  return const Center(child: Text("No conversations yet."));
                }

                return RefreshIndicator(
                  onRefresh: () => provider.fetchChatList(),
                  child: NotificationListener<ScrollNotification>(
                    onNotification: (notification) {
                      if (notification is ScrollUpdateNotification &&
                          notification.metrics.extentAfter < 300) {
                        // Provider guards (loading/hasMore/cursor)
                        // make repeated triggers harmless.
                        provider.loadMoreChatList();
                      }
                      return false;
                    },
                    child: ListView.builder(
                      itemCount:
                          provider.chatList.length +
                          (provider.isLoadingMoreChats ? 1 : 0),
                      itemBuilder: (context, index) {
                        if (index >= provider.chatList.length) {
                          return const Padding(
                            padding: EdgeInsets.symmetric(vertical: 16),
                            child: Center(
                              child: SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              ),
                            ),
                          );
                        }
                        final consumer = provider.chatList[index];
                        return MessengerListWidget(
                          consumer: consumer,
                          onTap: () {
                            // --- CORRECTED NAVIGATION ---
                            context.pushNamed(
                              AppUrls.messageConsumerScreen,
                              pathParameters: {'conversationId': consumer.id},
                              extra: {
                                'isGroup': consumer.isGroup,
                                'data': consumer.source,
                              },
                            );
                          },
                        );
                      },
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
