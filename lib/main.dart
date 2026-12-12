import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:feedback/feedback.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:learnza/app_config.dart';
import 'package:learnza/l10n/app_localizations.dart';
import 'package:learnza/locator/injector.dart' as di;
import 'package:learnza/providers/state/admin/admin_state_provider.dart';
import 'package:provider/provider.dart';
import 'package:sentry_flutter/sentry_flutter.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import 'firebase_options.dart';
import 'l10n/l10n.dart';
import 'providers/admin_provider.dart';
import 'providers/auth_provider.dart';
import 'providers/book_provider.dart';
import 'providers/course_provider.dart';
import 'providers/department_provider.dart';
import 'providers/groups_provider.dart';
import 'providers/post_provider.dart';
import 'providers/state/groups/groups_state_provider.dart';
import 'providers/state/libary/course_book_libary_state_provider.dart';
import 'providers/state/libary/download_books_libary_state_provider.dart';
import 'providers/state/libary/literature_book_library_state_provider.dart';
import 'providers/state/messanger/messanger_state_provider.dart';
import 'providers/state/posts/post_editor_sate_provider.dart';
import 'providers/state/posts/posts_state_provider.dart';
import 'providers/state/settings/settings_state_provider.dart';
import 'providers/state/student/libary_student_state_provider.dart';
import 'providers/state/user_preference_provider.dart';
import 'providers/student_provider.dart';
import 'providers/teacher_provider.dart';
import 'router/app_routers.dart';
import 'service/firebase_service.dart';
import 'service/notification_service.dart';
import 'service/presence_service.dart';
import 'utils/logger.dart';
import 'utils/theme.dart';

Future<void> main() async {
  FlutterError.onError = (FlutterErrorDetails details) {
    log.e("Caught FlutterError",
        error: details.exception, stackTrace: details.stack);
    Sentry.captureException(details.exception, stackTrace: details.stack);
  };

  // runApp is only reached inside SentryFlutter.init's appRunner below.
  // If Firebase/DI/config/notification init throws first, nothing was
  // ever drawn: permanent blank screen. The fallback shows a plain
  // error screen instead (provider/DI/router-free - those may be
  // exactly what failed). Flag set before runApp prevents double-runApp
  // if SentryFlutter.init throws after appRunner already ran.
  var startupAppStarted = false;
  void runStartupFallback() {
    if (startupAppStarted) return;
    startupAppStarted = true;
    WidgetsFlutterBinding.ensureInitialized();
    runApp(const _StartupErrorApp());
  }

  runZonedGuarded(() async {
    try {
      log.i("--- Application Starting ---");
      WidgetsFlutterBinding.ensureInitialized();
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
      log.i("Firebase Initialized.");

      await SystemChrome.setPreferredOrientations([
        DeviceOrientation.portraitUp,
        DeviceOrientation.portraitDown,
      ]);

      await di.init();
      log.i("Dependency Injector Initialized.");
      await di.injector.get<AppConfig>().setup();
      log.i("AppConfig Setup Complete.");

      // Initialize notification service
      await di.injector.get<NotificationService>().initialize();
      log.i("NotificationService Initialized.");

      await SentryFlutter.init(
        (options) {
          options.dsn = di.injector.get<AppConfig>().sentryDnsUrl;
          // 100% capture in debug (dev device); 10% in release so prod
          // event volume/cost drops ~90%. Profiles only attach to
          // sampled transactions. PII stays off explicitly (SDK default)
          // so user/IP/device data is not shipped to a third party.
          options.tracesSampleRate = kReleaseMode ? 0.1 : 1.0;
          // sentry_flutter still marks profilesSampleRate experimental;
          // suppression is scoped to this line (SDK v10 removing the
          // member will fail loudly at compile, which is desired).
          // ignore: experimental_member_use
          options.profilesSampleRate = kReleaseMode ? 0.1 : 1.0;
          options.sendDefaultPii = false;
        },
        appRunner: () {
          startupAppStarted = true;
          runApp(
            SentryWidget(
              child: const MyApp(),
            ),
          );
        },
      );
      log.i("Sentry Initialized. Running app.");
    } catch (e, stackTrace) {
      log.f("FATAL: Error during app initialization",
          error: e, stackTrace: stackTrace);
      Sentry.captureException(e, stackTrace: stackTrace);
      runStartupFallback();
    }
  }, (error, stackTrace) {
    log.f("FATAL: Uncaught error in zoned guard",
        error: error, stackTrace: stackTrace);
    Sentry.captureException(error, stackTrace: stackTrace);
    runStartupFallback();
  });
}

/// Bare error screen shown when app initialization fails before the
/// real app can start. Deliberately dependency-free (no providers, DI,
/// router, l10n, or ScreenUtil) and shows no raw exception text -
/// detail stays in the local log / Sentry.
class _StartupErrorApp extends StatelessWidget {
  const _StartupErrorApp();

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        body: Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'Learnza could not start. Please close and reopen the app. '
              'If this keeps happening, contact support.',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      ),
    );
  }
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ScreenUtilInit(
      designSize: kIsWeb ? const Size(1440, 900) : const Size(375, 812),
      minTextAdapt: true,
      builder: (_, child) {
        return MultiProvider(
          providers: [
            // Single shared instance with the GetIt singleton (registered
            // in provider_locator.dart): previously a second fresh
            // instance here meant in-memory prefs could diverge between
            // widget-tree consumers and injector consumers. .value (not
            // create:) so the provider never disposes the singleton.
            ChangeNotifierProvider<UserPreferenceProvider>.value(
              value: di.injector.get<UserPreferenceProvider>(),
            ),
            ChangeNotifierProvider(
              create: (_) => AuthProvider(
                di.injector.get<FirebaseService>(),
                notificationService: di.injector.get<NotificationService>(),
                presenceService: di.injector.get<PresenceService>(),
              ),
            ),
            ChangeNotifierProvider(
              create: (_) => AdminProvider(
                firebaseService: di.injector.get<FirebaseService>(),
              ),
            ),
            ChangeNotifierProvider(
              create: (_) => DepartmentProvider(
                firebaseService: di.injector.get<FirebaseService>(),
              ),
            ),
            ChangeNotifierProvider(
              create: (_) => CourseProvider(
                firebaseService: di.injector.get<FirebaseService>(),
              ),
            ),
            ChangeNotifierProvider(
              create: (_) => TeacherProvider(
                firebaseService: di.injector.get<FirebaseService>(),
              ),
            ),
            ChangeNotifierProvider(
              create: (_) => StudentProvider(
                firebaseService: di.injector.get<FirebaseService>(),
              ),
            ),
            ChangeNotifierProvider(
              create: (_) => PostProvider(
                firebaseService: di.injector.get<FirebaseService>(),
              ),
            ),
            ChangeNotifierProvider(
              create: (_) => BookProvider(
                firebaseService: di.injector.get<FirebaseService>(),
              ),
            ),
            ChangeNotifierProvider(
              create: (context) {
                return GroupsProvider(
                  firebaseService: di.injector.get<FirebaseService>(),
                );
              },
            ),
            ChangeNotifierProvider(
              create: (context) {
                return LibaryStudentStateProvider();
              },
            ),
            ChangeNotifierProvider(
              create: (context) {
                return DownloadBooksLibaryStateProvider();
              },
            ),
            ChangeNotifierProvider(
              create: (context) {
                return GroupsStateProvider();
              },
            ),
            ChangeNotifierProvider(
              create: (context) {
                return CourseBookLibaryStateProvider();
              },
            ),
            ChangeNotifierProvider(
              create: (context) {
                return LiteratureBookLibraryStateProvider();
              },
            ),
            ChangeNotifierProvider(
              create: (context) {
                return SettingsStateProvider();
              },
            ),
            ChangeNotifierProvider(
              create: (context) {
                return PostsStateProvider();
              },
            ),
            ChangeNotifierProvider(
              create: (context) {
                return PostEditorStateProvider();
              },
            ),
            ChangeNotifierProvider(
              create: (context) {
                return MessengerStateProvider();
              },
            ),
            ChangeNotifierProvider(
              create: (context) {
                return AdminStateProvider();
              },
            ),
          ],
          child: Consumer<UserPreferenceProvider>(
            builder: (context, userPreferenceProvider, _) {
              if (!userPreferenceProvider.isInitialized) {
                return const MaterialApp(
                  home: Scaffold(
                    body: Center(
                      child: CircularProgressIndicator(),
                    ),
                  ),
                );
              }

              // BetterFeedback ancestor: without it, BetterFeedback.of()
              // in the drawer/about feedback buttons asserted/threw and
              // no feedback UI ever appeared (#106).
              return BetterFeedback(
                child: ShadApp.router(
                  debugShowCheckedModeBanner: false,
                  locale: Locale(
                    userPreferenceProvider.currentLanguage,
                  ),
                  localizationsDelegates: const [
                    AppLocalizations.delegate,
                    GlobalMaterialLocalizations.delegate,
                    GlobalWidgetsLocalizations.delegate,
                    GlobalCupertinoLocalizations.delegate,
                  ],
                  supportedLocales: L10n.all,
                  title: 'Shadananda',
                  theme: userPreferenceProvider.isDarkMode
                      ? darkThemeData
                      : lightThemeData,
                  routerConfig: AppRouters.router,
                ),
              );
            },
          ),
        );
      },
    );
  }
}
