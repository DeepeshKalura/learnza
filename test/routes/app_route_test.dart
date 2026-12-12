import 'package:firebase_auth/firebase_auth.dart' hide AuthProvider;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:learnza/locator/injector.dart' as di;
import 'package:learnza/providers/auth_provider.dart';
import 'package:learnza/router/app_routers.dart';
import 'package:learnza/service/firebase_service.dart';
import 'package:learnza/service/internet_connectivity_service.dart';
import 'package:mockito/mockito.dart';
import 'package:provider/provider.dart';

import 'app_route_test.mocks.dart';

class MockAuthProvider extends Mock implements AuthProvider {}

class MockFirebaseAuth extends Mock implements FirebaseAuth {}

void main() {
  late MockFirebaseService mockFirebaseService;
  late MockInternetConnectivityService mockInternetConnectivityService;
  late MockAuthProvider mockAuthProvider;
  late MockFirebaseAuth mockFirebaseAuth;

  setUp(() async {
    await di.injector.reset();

    mockFirebaseService = MockFirebaseService();
    mockInternetConnectivityService = MockInternetConnectivityService();
    mockAuthProvider = MockAuthProvider();
    mockFirebaseAuth = MockFirebaseAuth();

    when(mockFirebaseService.auth).thenReturn(mockFirebaseAuth);
    when(mockFirebaseAuth.currentUser).thenReturn(null);
    when(
      mockInternetConnectivityService.checkConnectivity(),
    ).thenAnswer((_) async => false);

    di.injector.registerSingleton<FirebaseService>(mockFirebaseService);
    di.injector.registerSingleton<InternetConnectivityService>(
      mockInternetConnectivityService,
    );
  });

  tearDown(() async {
    await di.injector.reset();
  });

  group('roleBasedRedirect', () {
    testWidgets('offline connectivity routes /auth to /offline-library', (
      tester,
    ) async {
      final router = GoRouter(
        initialLocation: '/auth',
        routes: [
          GoRoute(
            path: '/auth',
            redirect: roleBasedRedirect,
            builder: (_, __) => const Text('login'),
          ),
          GoRoute(
            path: '/offline-library',
            builder: (_, __) => const Text('offline'),
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        ChangeNotifierProvider<AuthProvider>.value(
          value: mockAuthProvider,
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('offline'), findsOneWidget);
      expect(find.text('login'), findsNothing);
    });
  });
}
