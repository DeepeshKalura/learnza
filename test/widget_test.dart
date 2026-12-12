import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:learnza/model/app_enums.dart';
import 'package:learnza/model/users/users_model.dart';
import 'package:learnza/screen/common/widget/user_card_widget.dart';

void main() {
  testWidgets('UserCardCommonWidget shows name, email, role and online state', (
    tester,
  ) async {
    final user = UsersModel(
      role: UserRole.student,
      uid: 'u1',
      email: 'a@b.c',
      fullName: 'Test User',
      // Local asset path (not http): CustomImageWidget loads it via
      // Image.asset. Deliberately ig_shadanda.png - untouched by the
      // WebP conversion in this batch.
      profileImageURL: 'assets/images/ig_shadanda.png',
      batch: '2080',
      isOnline: true,
      createdAt: DateTime(2025, 1, 1),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: UserCardCommonWidget(user: user)),
      ),
    );
    await tester.pump();

    expect(find.text('Test User'), findsOneWidget);
    expect(find.text('a@b.c'), findsOneWidget);
    expect(find.text('Student'), findsOneWidget);
    expect(find.text('Online'), findsOneWidget);
    expect(find.byIcon(Icons.school), findsOneWidget);
  });
}
