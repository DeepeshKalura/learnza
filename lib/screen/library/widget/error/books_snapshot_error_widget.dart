import 'package:feedback_github/feedback_github.dart';
import 'package:flutter/material.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '/utils/theme.dart';
import '../../../../app_config.dart';
import '../../../../gen/assets.gen.dart';
import '../../../../locator/injector.dart' as di;
import '../../../../utils/logger.dart';

class BooksSnapshotErrorWidget extends StatelessWidget {
  const BooksSnapshotErrorWidget({super.key, required this.errorMessage});

  final String errorMessage;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          // Tell user that something went wrong

          Text(
            'Something went wrong',
            style: ShadTheme.of(
              context,
            ).textTheme.h2.copyWith(color: primaryColor),
          ),
          const SizedBox(height: 20),

          SvgPicture.asset(Assets.icons.icSomthingWentWrong.path),

          // Error Message
          const SizedBox(height: 20),
          SizedBox(
            width: MediaQuery.of(context).size.width * 0.8,
            child: Text(
              errorMessage,
              style: ShadTheme.of(
                context,
              ).textTheme.h3.copyWith(color: primaryColor),
              overflow: TextOverflow.ellipsis,
              maxLines: 2,
            ),
          ),

          // Retry Button
          const SizedBox(height: 20),
          SizedBox(
            width: MediaQuery.of(context).size.width * 0.8,
            child: ShadButton(
              size: ShadButtonSize.lg,
              backgroundColor: primaryColor,
              onPressed: () {
                final githubtoken = di.injector<AppConfig>().githubToken;
                final repoUrl = di.injector<AppConfig>().repoUrl;
                BetterFeedback.of(context)
                    .showAndUploadToGitHub(
                      repoUrl: repoUrl,
                      gitHubToken: githubtoken,
                      deviceInfo: true,
                      packageInfo: true,
                      labels: ['feedback', 'issue', 'enhancement', 'bug'],
                      extraData:
                          'Books library error: $errorMessage\n${StackTrace.current}',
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
              child: Text(
                'Contact Developer',
                style: ShadTheme.of(context).textTheme.h4.copyWith(
                      color: Colors.white,
                    ),
              ),
            ),
          )
        ],
      ),
    );
  }
}
