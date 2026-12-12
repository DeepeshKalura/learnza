import 'package:feedback_github/feedback_github.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:learnza/l10n/app_localizations.dart';
import 'package:learnza/locator/injector.dart' as di;
import 'package:provider/provider.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../../../app_config.dart';
import '../../../providers/auth_provider.dart';
import '../../../router/app_urls.dart';
import '../../../utils/logger.dart';
import '../../../utils/resource_util.dart';
import 'custom_image_widget.dart';

class DrawerWidget extends StatelessWidget {
  const DrawerWidget({super.key, required this.currentIndex});

  final int currentIndex;

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user;
    return Drawer(
      child: Column(
        children: [
          UserAccountsDrawerHeader(
            decoration: BoxDecoration(
              color: ShadTheme.of(context).colorScheme.primary,
            ),
            currentAccountPicture: CustomImageWidget(
              imageUrl: user?.profileImageURL,
              defaultImageAsset: ResourceUtil.defaultProfileImage,
            ),
            accountName: Text(
              user?.fullName ?? 'John Doe',
              style: ShadTheme.of(context).textTheme.h4.copyWith(
                    fontWeight: FontWeight.bold,
                    color: ShadTheme.of(context).colorScheme.background,
                  ),
            ),
            accountEmail: Text(
              user?.email ?? 'johndoe@example.com',
              style: ShadTheme.of(context).textTheme.p.copyWith(
                    fontSize: 14,
                    color: ShadTheme.of(context).colorScheme.background,
                  ),
            ),
          ),
          // Navigation menu
          Expanded(
            child: ListView(
              children: [
                ListTile(
                  leading: const Icon(
                    Icons.person_outline,
                  ),
                  title: Text(
                    AppLocalizations.of(context)?.profileDrawer ?? 'Profile',
                    style: ShadTheme.of(context).textTheme.table,
                  ),
                  onTap: () {
                    context.pushNamed(AppUrls.profileStudentScreen);
                  },
                ),
                // if (user?.role == UserRole.admin)
                //   ListTile(
                //     leading: const Icon(
                //       Icons.supervised_user_circle_outlined,
                //     ),
                //     title: Text(
                //       AppLocalizations.of(context)?.adminDrawer ?? 'Admin',
                //       style: ShadTheme.of(context).textTheme.table,
                //     ),
                //     onTap: () {
                //       context.pushNamed(AppUrls.homeStudentScreen);
                //     },
                //   ),
                ListTile(
                  leading: const Icon(
                    LucideIcons.settings,
                  ),
                  title: Text(
                    AppLocalizations.of(context)?.settingDrawer ?? 'Settings',
                    style: ShadTheme.of(context).textTheme.table,
                  ),
                  onTap: () {
                    context.pushNamed(AppUrls.settingCommonScreen);
                  },
                ),
                ListTile(
                  leading: const Icon(
                    Icons.feedback_outlined,
                  ),
                  title: Text(
                    AppLocalizations.of(context)?.feedbackDrawer ?? 'Feedback',
                    style: ShadTheme.of(context).textTheme.table,
                  ),
                  onTap: () {
                    final githubtoken = di.injector<AppConfig>().githubToken;
                    final repoUrl = di.injector<AppConfig>().repoUrl;
                    BetterFeedback.of(context)
                        .showAndUploadToGitHub(
                          repoUrl: repoUrl,
                          gitHubToken: githubtoken,
                          deviceInfo: true,
                          packageInfo: true,
                          labels: ['feedback', 'issue', 'enhancement', 'bug'],
                          extraData: StackTrace.current.toString(),
                          onSucces: (_) {
                            log.i('Feedback submitted to GitHub');
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('Feedback sent')),
                              );
                            }
                          },
                          onError: (Object error) {
                            log.e('Feedback upload failed', error: error);
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                      'Could not send feedback. Please try again.'),
                                ),
                              );
                            }
                          },
                        )
                        .ignore();
                  },
                ),
                ListTile(
                  leading: const Icon(
                    LucideIcons.loaderPinwheel,
                  ),
                  title: Text(
                    AppLocalizations.of(context)?.teacherDrawer ?? 'Teacher',
                    style: ShadTheme.of(context).textTheme.table,
                  ),
                  onTap: () {
                    context.pushNamed(AppUrls.teacherAboutScreen);
                  },
                ),
                ListTile(
                  leading: const Icon(
                    LucideIcons.shell,
                  ),
                  title: Text(
                    AppLocalizations.of(context)?.studentUnionDrawer ??
                        'Student Union',
                    style: ShadTheme.of(context).textTheme.table,
                  ),
                  onTap: () {
                    context.pushNamed(AppUrls.studentUnionAboutScreen);
                  },
                ),
                ListTile(
                  leading: const Icon(
                    LucideIcons.badgeInfo,
                  ),
                  title: Text(
                    AppLocalizations.of(context)?.aboutDrawer ?? 'About',
                    style: ShadTheme.of(context).textTheme.table,
                  ),
                  onTap: () {
                    context.pushNamed(AppUrls.aboutScreen);
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
