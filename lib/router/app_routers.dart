import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:learnza/locator/injector.dart' as di;
import 'package:learnza/model/course/courses_model.dart';
import 'package:learnza/screen/admin/admin_screen.dart';
import 'package:provider/provider.dart';

import '/model/app_enums.dart';
import '../interface/messenger_interface.dart';
import '../model/books/books_model.dart';
import '../model/groups/groups_model.dart';
import '../model/posts/posts_model.dart';
import '../model/users/users_model.dart';
import '../providers/auth_provider.dart';
import '../screen/about/about_shadananda_screen.dart';
import '../screen/about/student_union_about_screen.dart';
import '../screen/about/teacher_about_screen.dart';
import '../screen/auth/authentication_screen.dart';
import '../screen/auth/forgot_password_screen.dart';
import '../screen/common/library/offline_libaray_common_screen.dart';
import '../screen/common/splash/splash_screen.dart';
import '../screen/library/anna_web_view_screen.dart';
import '../screen/library/course_book_list_screen.dart';
import '../screen/library/library_student_screen.dart';
import '../screen/library/read_book_read_screen.dart';
import '../screen/library/search_book_student_screen.dart';
import '../screen/library/user_library_screen.dart';
import '../screen/library/widget/book_card_widget.dart';
import '../screen/messenger/consumer_messenger_screen.dart';
import '../screen/messenger/groups_student_screen.dart';
import '../screen/messenger/search_messanger_screen.dart';
import '../screen/messenger/widget/groups_details_screen.dart';
import '../screen/post/post_detail_by_id_screen.dart';
import '../screen/post/posts_screen.dart';
import '../screen/setting/setting_screen.dart';
import '../screen/student/blogs/deatail_blog_student.dart';
import '../screen/student/home_student_screen.dart';
import '../screen/student/profile/profile_student_screen.dart';
import '../screen/student/profile/user_profile_screen.dart';
import '../service/firebase_service.dart';
import '../service/internet_connectivity_service.dart';
import '../utils/logger.dart';
import 'animation.dart';
import 'app_urls.dart';

final rootNavigatorKey = GlobalKey<NavigatorState>();

class AppRouters {
  static final router = GoRouter(
    debugLogDiagnostics: true,
    initialLocation: '/',
    navigatorKey: rootNavigatorKey,
    errorBuilder: (context, state) {
      return Scaffold(
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text('Error: ${state.error}'),
            ],
          ),
        ),
      );
    },
    routes: [
      // Public routes

      GoRoute(
        path: "/",
        name: AppUrls.loadingCommonScreen,
        builder: (context, state) => const SplashScreen(),
      ),

      GoRoute(
        path: "/auth",
        name: AppUrls.authenticationScreen,
        builder: (context, state) => const AuthenticationScreen(),
        redirect: roleBasedRedirect,
      ),

      GoRoute(
        path: "/admin",
        name: AppUrls.adminScreen,
        builder: (context, state) => const AdminScreen(),
      ),
      GoRoute(
        path: "/about",
        name: AppUrls.aboutScreen,
        builder: (context, state) => const AboutShadanandaScreen(),
      ),

      GoRoute(
        path: "/setting",
        name: AppUrls.settingCommonScreen,
        builder: (context, state) => const SettingScreen(),
      ),

      GoRoute(
        path: "/offline-library",
        name: AppUrls.offlineLibarayCommonScreen,
        builder: (context, state) => const OfflineLibraryCommonScreen(),
      ),

      GoRoute(
        path: "/posts",
        name: AppUrls.postStudentScreen,
        builder: (context, state) => const PostStudentScreen(),
      ),
      GoRoute(
        path: "/forgot-password",
        name: AppUrls.forgotPasswordAuthScreen,
        builder: (context, state) => const ForgotPasswordAuthScreen(),
      ),

      GoRoute(
        path: "/anna-web-view",
        name: AppUrls.annaWebViewScreen,
        builder: (context, state) {
          final extra = state.extra;
          final url = extra is Map ? extra['url'] : null;
          final book = extra is Map ? extra['book'] : null;
          if (url is! String || book is! BooksModel) {
            return const Scaffold(
              body: Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Text(
                    'This book is no longer available. Open it from the Library.',
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            );
          }
          return AnnaWebViewScreen(url: url, book: book);
        },
      ),

      GoRoute(
          path: '/profile',
          name: AppUrls.userProfileScreen,
          builder: (context, state) {
            // extra is null on refresh/deep-link: degrade, don't throw
            // in the builder (batch-6 read-book pattern).
            final extra = state.extra;
            final user = extra is Map ? extra['user'] : null;
            if (user is! UsersModel) {
              return const Scaffold(
                body: Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Text(
                      'This profile is no longer available. Open it from the chat or users list.',
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              );
            }
            return UserProfileScreen(user: user);
          }),

      GoRoute(
        path: "/download-page",
        name: AppUrls.downloadBookScreen,
        builder: (context, state) {
          final extra = state.extra;
          final bookUrl = extra is Map ? extra['bookUrl'] : null;
          final book = extra is Map ? extra['book'] : null;
          if (bookUrl is! String || book is! BooksModel) {
            return const Scaffold(
              body: Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Text(
                    'This book is no longer available. Open it from the Library.',
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            );
          }
          return BookDownloadScreen(bookUrl: bookUrl, booksModel: book);
        },
      ),

      // here will exit authenticated student routes
      GoRoute(
        path: "/student",
        // redirect: studentRoutesRedirect,
        name: AppUrls.homeStudentScreen,
        builder: (context, state) => const HomeStudentScreen(),
        routes: [
          GoRoute(
            path: "/library-hall",
            name: AppUrls.libraryHallScreen,
            builder: (context, state) {
              return const UserLibraryScreen();
            },
          ),
          GoRoute(
            path: "/profile",
            name: AppUrls.profileStudentScreen,
            builder: (context, state) => const ProfileStudentScreen(),
          ),
          GoRoute(
            path: '/library',
            name: AppUrls.libraryStudentScreen,
            builder: (context, state) {
              return const LibraryStudentScreen();
            },
          ),
          GoRoute(
            path: "/groups",
            name: AppUrls.groupsStudentScreen,
            builder: (context, state) => const GroupsStudentScreen(),
          ),
          GoRoute(
            path: '/read-book',
            name: AppUrls.readBookReadScreen,
            builder: (context, state) {
              // state.extra is null on web refresh / deep-link / state
              // restoration (only in-memory navigation carries it):
              // previously state.extra! + cast threw in the builder.
              final extra = state.extra;
              final book = extra is Map ? extra['book'] : null;
              if (book is! BooksModel) {
                return const Scaffold(
                  body: Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Text(
                        'This book is no longer available. Open it from the Library.',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
                );
              }
              return ReadBookReadScreen(book: book);
            },
          ),
          GoRoute(
            path: "/groups-detail",
            name: AppUrls.groupDetailStudentScreen,
            builder: (context, state) {
              final extra = state.extra;
              final group = extra is Map ? extra['group'] : null;
              if (group is! GroupsModel) {
                return const Scaffold(
                  body: Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Text(
                        'This group is no longer available. Open it from your groups or messages.',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
                );
              }
              return GroupDetailsScreen(group: group);
            },
          ),
          GoRoute(
            path: '/search',
            name: AppUrls.searchBooksStudentScreen,
            builder: (context, state) {
              // Degrade instead of crashing: the screen already renders
              // its own empty state for an empty book list.
              final extra = state.extra;
              final query = extra is Map ? extra['searchQuery'] : null;
              final books = extra is Map ? extra['books'] : null;
              return SearchBookStudentScreen(
                searchQuery: query is String ? query : 'Search',
                books: books is List<BooksModel> ? books : const <BooksModel>[],
              );
            },
          ),
          GoRoute(
            path: '/detail-blog',
            name: AppUrls.detailBlogStudentScreen,
            builder: (context, state) {
              final extra = state.extra;
              final post = extra is Map ? extra['post'] : null;
              if (post is! PostsModel) {
                return const Scaffold(
                  body: Center(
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
              return DetailBlogStudentScreen(post: post);
            },
          ),
          GoRoute(
            path: '/course-book-list',
            name: AppUrls.courseBookListScreen,
            builder: (context, state) {
              final extra = state.extra;
              final course = extra is Map ? extra['course'] : null;
              final year = extra is Map ? extra['year'] : null;
              if (course is! CoursesModel || year is! int) {
                return const Scaffold(
                  body: Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Text(
                        'This course is no longer available. Open it from the Library.',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
                );
              }
              return CourseBookListScreen(course: course, year: year);
            },
          ),
          GoRoute(
            path: '/about/student-union',
            name: AppUrls.studentUnionAboutScreen,
            builder: (context, state) {
              return const StudentUnionAboutScreen();
            },
          ),
          GoRoute(
            path: "/about/teacher",
            name: AppUrls.teacherAboutScreen,
            builder: (context, state) => const TeacherAboutScreen(),
          ),
          GoRoute(
            path: "/messenger/search",
            name: AppUrls.searchMessengerScreen,
            pageBuilder: (context, state) {
              return SearchMessengerPage(
                child: const SearchMessengerScreen(),
              );
            },
          ),
          GoRoute(
            path: "messenger/:conversationId", // Use path parameter
            name: AppUrls.messageConsumerScreen,
            builder: (context, state) {
              final conversationId = state.pathParameters['conversationId']!;
              // Extra-less entry (refresh/deep-link/restore): fall back
              // to fetch-by-id in the screen instead of crashing here.
              // Extra-present path is unchanged (full object passed to
              // avoid an extra fetch, isGroup derived from its type).
              final extra = state.extra;
              final data = extra is Map ? extra['data'] : null;
              if (data is UsersModel || data is GroupsModel) {
                final interface = MessengerInterface(data);
                return ConsumerMessengerScreen(
                  conversationId: conversationId,
                  isGroup: interface.isGroup,
                  interface: interface,
                );
              }
              return ConsumerMessengerScreen(conversationId: conversationId);
            },
          ),
          GoRoute(
            path: "post/:postId",
            name: AppUrls.postDetailByIdScreen,
            builder: (context, state) {
              final postId = state.pathParameters['postId']!;
              // Extra-present path (future callers): render directly,
              // no fetch. Extra-less (URL/refresh): fetch by id.
              final extra = state.extra;
              final post = extra is Map ? extra['post'] : null;
              if (post is PostsModel) {
                return DetailBlogStudentScreen(post: post);
              }
              return PostDetailByIdScreen(postId: postId);
            },
          )
        ],
      ),
    ],
  );
}

String? studentRoutesRedirect(BuildContext context, GoRouterState state) {
  final authProvider = context.read<AuthProvider>();

  if (authProvider.user?.role == UserRole.student) {
    return null;
  } else {
    return '/unauthorized';
  }
}

Future<String?> roleBasedRedirect(
    BuildContext context, GoRouterState state) async {
  final firebaseUser = di.injector.get<FirebaseService>().auth.currentUser;

  final authProvider = context.read<AuthProvider>();
  final internetConnectivityService =
      di.injector.get<InternetConnectivityService>();

  if (!await internetConnectivityService.checkConnectivity()) {
    return '/offline-library';
  }

  if (firebaseUser == null) {
    return '/auth';
  }

  try {
    await authProvider.getUser(firebaseUser.uid);
  } catch (_) {
    // Cold-start profile load failed (missing doc / Firestore error):
    // getUser rethrows, so the null-user branch below was unreachable
    // and the throw escaped the redirect - and the persisted session
    // retried the same failing load on every launch. Same rollback
    // policy login() shipped in batch 1: clear the session, then let
    // the /auth builder render (return null, no redirect loop).
    log.w('Profile load failed on /auth redirect; clearing session');
    try {
      await authProvider.logout();
    } catch (_) {
      try {
        await di.injector.get<FirebaseService>().auth.signOut();
      } catch (_) {}
    }
    return null;
  }
  var user = authProvider.user;

  if (user == null) {
    return '/auth';
  } else {
    return '/student';
  }
}
