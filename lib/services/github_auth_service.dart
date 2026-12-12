import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import 'user_profile_service.dart';
import 'user_session_service.dart';

enum WelcomeOAuthProvider {
  github('GitHub'), apple('Apple'), microsoft('Microsoft');

  const WelcomeOAuthProvider(this.label);
  final String label;

  static const offeredProviders = [WelcomeOAuthProvider.github];

  AuthProvider create() => switch (this) {
    WelcomeOAuthProvider.github => GithubAuthProvider()
      ..addScope('read:user')
      ..addScope('user:email')
      ..setCustomParameters({'allow_signup': 'true'}),
    WelcomeOAuthProvider.apple => AppleAuthProvider()..addScope('email')..addScope('name'),
    WelcomeOAuthProvider.microsoft => MicrosoftAuthProvider(),
  };

  static bool supportsSession(String? value) => values.any((provider) => provider.name == value);
}

typedef GitHubAuthService = SocialAuthService;

class SocialAuthService {
  SocialAuthService._();

  static final FirebaseAuth _firebaseAuth = FirebaseAuth.instance;

  static String? lastError;

  static Future<User?> signInWithGitHub({FirebaseAuth? auth}) => signIn(WelcomeOAuthProvider.github, auth: auth);

  static Future<void> linkToCurrentAccount(AuthProvider provider, {FirebaseAuth? auth}) async {
    final user = (auth ?? _firebaseAuth).currentUser;
    if (user == null || user.isAnonymous) throw StateError('Sign in to your existing account first.');
    if (kIsWeb) {
      await user.linkWithPopup(provider);
    } else {
      await user.linkWithProvider(provider);
    }
  }

  static Future<User?> signIn(WelcomeOAuthProvider method, {FirebaseAuth? auth}) async {
    lastError = null;
    final brand = method.label;

    try {
      final firebaseAuth = auth ?? _firebaseAuth;
      final provider = method.create();
      final User? current = firebaseAuth.currentUser;
      UserCredential credential;

      if (kIsWeb) {
        credential = current?.isAnonymous == true
            ? await current!.linkWithPopup(provider)
            : await firebaseAuth.signInWithPopup(provider);
      } else {
        credential = current?.isAnonymous == true
            ? await current!.linkWithProvider(provider)
            : await firebaseAuth.signInWithProvider(provider);
      }

      final User? user = credential.user;
      if (user == null) {
        lastError =
            '$brand Sign-In completed, but no Firebase user was returned.';
        return null;
      }

      await _saveUserSession(user, method);
      return user;
    } on FirebaseAuthException catch (error) {
      lastError = _firebaseErrorMessage(error, brand);
      debugPrint(
        '$brand Sign-In FirebaseAuthException: '
        '${error.code}: ${error.message}',
      );
      return null;
    } catch (error) {
      final text = error.toString().toLowerCase();
      if (text.contains('cancel') || text.contains('aborted')) {
        lastError = '$brand Sign-In was cancelled.';
      } else {
        lastError = 'Unable to sign in with $brand. Please try again.';
      }
      debugPrint('$brand Sign-In error: $error');
      return null;
    }
  }

  static Future<void> _saveUserSession(User user, WelcomeOAuthProvider method) async {
    await user.reload();
    await user.getIdToken(true);
    await UserProfileService.rememberName(user.uid, user.displayName);
    await UserSessionService.saveProviderLogin(method.name);
  }

  static String _firebaseErrorMessage(FirebaseAuthException error, String brand) {
    switch (error.code) {
      case 'account-exists-with-different-credential':
        return 'Sign in with your original method, then link $brand in Settings to use the same progress.';
      case 'credential-already-in-use':
      case 'email-already-in-use':
        return 'This $brand credential is already linked to another account.';
      case 'invalid-credential':
      case 'invalid-oauth-client-id':
        return '$brand returned an invalid or expired authentication credential.';
      case 'operation-not-allowed':
        return '$brand Sign-In is not enabled for this Firebase project.';
      case 'popup-closed-by-user':
      case 'cancelled-popup-request':
        return '$brand Sign-In was cancelled.';
      case 'network-request-failed':
        return 'A network error occurred. Please check your internet connection.';
      case 'too-many-requests':
        return 'Too many sign-in attempts. Please wait and try again.';
      case 'user-disabled':
        return 'This account has been disabled.';
      default:
        if (kDebugMode && error.message != null) {
          return '$brand Sign-In failed: ${error.message}';
        }
        return 'Unable to sign in with $brand. Please try again.';
    }
  }

  static User? get currentUser => _firebaseAuth.currentUser;

  static bool get isSignedIn => _firebaseAuth.currentUser != null;

  static Future<void> signOut({FirebaseAuth? auth}) async {
    await (auth ?? _firebaseAuth).signOut();
    await UserSessionService.clearSession();
    lastError = null;
  }
}
