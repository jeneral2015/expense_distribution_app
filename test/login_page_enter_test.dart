import 'dart:async';

import 'package:expense_distribution_app/pages/auth/login_page.dart';
import 'package:expense_distribution_app/services/auth_service.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

class _FakeUserCredential implements UserCredential {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeAuthService extends ChangeNotifier implements AuthService {
  int signInCalls = 0;
  String? lastEmail;
  String? lastPassword;
  Completer<void>? pendingSignIn;

  @override
  Future<void> setRememberMe(bool value) async {}

  @override
  Future<UserCredential> signIn({
    required String email,
    required String password,
  }) async {
    signInCalls++;
    lastEmail = email;
    lastPassword = password;
    if (pendingSignIn != null) {
      await pendingSignIn!.future;
    }
    return _FakeUserCredential();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  group('LoginPage Enter key navigation and submission', () {
    testWidgets(
        'Enter in email moves focus to password, and Enter in password submits login',
        (tester) async {
      final fakeAuth = _FakeAuthService();
      final router = GoRouter(
        initialLocation: '/login',
        routes: [
          GoRoute(
            path: '/login',
            builder: (context, state) => LoginPage(auth: fakeAuth),
          ),
          GoRoute(
            path: '/main',
            builder: (context, state) => const Scaffold(body: Text('Main Page')),
          ),
        ],
      );

      await tester.pumpWidget(MaterialApp.router(routerConfig: router));
      await tester.pumpAndSettle();

      final emailField = find.byType(TextFormField).at(0);
      final passwordField = find.byType(TextFormField).at(1);

      await tester.enterText(emailField, 'user@example.com');
      await tester.testTextInput.receiveAction(TextInputAction.next);
      await tester.pumpAndSettle();

      // Password field's EditableText must now hold primary focus.
      final passwordEditable = tester.widget<EditableText>(
        find.descendant(
          of: passwordField,
          matching: find.byType(EditableText),
        ),
      );
      expect(passwordEditable.focusNode.hasFocus, isTrue);

      await tester.enterText(passwordField, 'secret123');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();

      expect(fakeAuth.signInCalls, 1);
      expect(fakeAuth.lastEmail, 'user@example.com');
      expect(fakeAuth.lastPassword, 'secret123');
      expect(find.text('Main Page'), findsOneWidget);
    });

    testWidgets('Enter in password does not double-submit while loading',
        (tester) async {
      final completer = Completer<void>();
      final fakeAuth = _FakeAuthService()..pendingSignIn = completer;
      final router = GoRouter(
        initialLocation: '/login',
        routes: [
          GoRoute(
            path: '/login',
            builder: (context, state) => LoginPage(auth: fakeAuth),
          ),
          GoRoute(
            path: '/main',
            builder: (context, state) => const Scaffold(body: Text('Main Page')),
          ),
        ],
      );

      await tester.pumpWidget(MaterialApp.router(routerConfig: router));
      await tester.pumpAndSettle();

      await tester.enterText(
          find.byType(TextFormField).at(0), 'user@example.com');
      await tester.enterText(find.byType(TextFormField).at(1), 'secret123');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();

      // Press done again while signIn is still in flight.
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();

      expect(fakeAuth.signInCalls, 1);

      completer.complete();
      await tester.pumpAndSettle();
      expect(find.text('Main Page'), findsOneWidget);
    });
  });
}
