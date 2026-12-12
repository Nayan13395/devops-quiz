import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'package:devops_quiz/l10n/app_localizations.dart';
import 'package:devops_quiz/screens/login_screen.dart';
import 'package:devops_quiz/services/user_session_service.dart';
import 'package:devops_quiz/services/github_auth_service.dart';

class _Credential extends Fake implements UserCredential {
  _Credential(this.user);

  @override
  final User? user;
}

class _User extends Fake implements User {
  _User({this.isAnonymous = false, this.refreshError});

  @override
  final bool isAnonymous;
  final FirebaseAuthException? refreshError;
  int linkCalls = 0;

  @override
  String get uid => 'test-user';

  @override
  String? get displayName => null;

  @override
  Future<void> reload() async {
    if (refreshError != null) throw refreshError!;
  }

  @override
  Future<String?> getIdToken([bool forceRefresh = false]) async => 'test-token';

  @override
  Future<UserCredential> linkWithProvider(AuthProvider provider) async {
    linkCalls++;
    return _Credential(_User());
  }
}

class _Auth extends Fake implements FirebaseAuth {
  _Auth({this.currentUser, this.result, this.error});

  @override
  User? currentUser;
  final User? result;
  final FirebaseAuthException? error;
  int signInCalls = 0;
  bool signedOut = false;

  @override
  Future<UserCredential> signInWithProvider(AuthProvider provider) async {
    signInCalls++;
    if (error != null) throw error!;
    return _Credential(result);
  }

  @override
  Future<void> signOut() async {
    signedOut = true;
    currentUser = null;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('GitHub authenticates, refreshes and persists its session', () async {
    final user = _User();
    final auth = _Auth(result: user);
    expect(await GitHubAuthService.signInWithGitHub(auth: auth), same(user));
    expect(auth.signInCalls, 1);
    expect(await UserSessionService.getLoginType(), 'github');
  });

  test('GitHub links an anonymous identity rather than replacing it', () async {
    final user = _User(isAnonymous: true);
    final auth = _Auth(currentUser: user);
    expect(await GitHubAuthService.signInWithGitHub(auth: auth), isNotNull);
    expect(user.linkCalls, 1);
    expect(auth.signInCalls, 0);
    expect(await UserSessionService.getLoginType(), 'github');
  });

  test(
    'GitHub cancellation and provider errors leave guest state intact',
    () async {
      for (final code in ['popup-closed-by-user', 'operation-not-allowed']) {
        await UserSessionService.continueAsGuest();
        final auth = _Auth(error: FirebaseAuthException(code: code));
        expect(await GitHubAuthService.signInWithGitHub(auth: auth), isNull);
        expect(GitHubAuthService.lastError, isNotEmpty);
        expect(await UserSessionService.getLoginType(), 'guest');
      }
    },
  );

  test('GitHub rejects missing credentials and refresh failures', () async {
    await UserSessionService.continueAsGuest();
    final existing = _User();
    expect(
      await GitHubAuthService.signInWithGitHub(
        auth: _Auth(currentUser: existing),
      ),
      isNull,
    );
    expect(await UserSessionService.getLoginType(), 'guest');
    final user = _User(
      refreshError: FirebaseAuthException(code: 'network-request-failed'),
    );
    expect(
      await GitHubAuthService.signInWithGitHub(auth: _Auth(result: user)),
      isNull,
    );
    expect(await UserSessionService.getLoginType(), 'guest');
  });

  test('GitHub sign-out clears Firebase and persisted login state', () async {
    await UserSessionService.saveGitHubLogin();
    final auth = _Auth(currentUser: _User());
    await GitHubAuthService.signOut(auth: auth);
    expect(auth.signedOut, isTrue);
    expect(await UserSessionService.getLoginType(), isNull);
  });
  testWidgets('login screen renders GitHub alongside Google', (tester) async {
    SharedPreferences.setMockInitialValues({});

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('en'),
        home: const LoginScreen(),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('Continue with Google'), findsOneWidget);
    expect(find.text('Continue with GitHub'), findsOneWidget);
  });

  test('GitHub login type is persisted and restored', () async {
    SharedPreferences.setMockInitialValues({});

    await UserSessionService.saveGitHubLogin();
    expect(await UserSessionService.getLoginType(), 'github');
    expect(await UserSessionService.isGitHubUser(), isTrue);

    await UserSessionService.clearSession();
  });

  for (final method in [WelcomeOAuthProvider.apple, WelcomeOAuthProvider.microsoft]) {
    test('${method.label} signs in, links guests and preserves state on cancellation', () async {
      expect(method.create().providerId, '${method.name}.com');
      expect(await SocialAuthService.signIn(method, auth: _Auth(result: _User())), isNotNull);
      expect(await UserSessionService.getLoginType(), method.name);
      final guest = _User(isAnonymous: true);
      expect(await SocialAuthService.signIn(method, auth: _Auth(currentUser: guest)), isNotNull);
      expect(guest.linkCalls, 1);
      await UserSessionService.continueAsGuest();
      expect(await SocialAuthService.signIn(method, auth: _Auth(error: FirebaseAuthException(code: 'popup-closed-by-user'))), isNull);
      expect(await UserSessionService.getLoginType(), 'guest');
    });
  }
}
