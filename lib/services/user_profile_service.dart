import 'dart:ui';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'name_localizer.dart';

class UserProfileService {
  UserProfileService._();

  static SharedPreferences? _store;

  static Future<void> loadNames() async {
    _store = await SharedPreferences.getInstance();
  }

  static Future<void> rememberName(String uid, String? displayName) async {
    final name = displayName?.trim() ?? '';
    if (name.isEmpty || uid.isEmpty) return;
    final store = _store ??= await SharedPreferences.getInstance();
    await store.setString('google_display_name_v1_$uid', name);
  }

  static String? nameForAccount(String? uid, String? googleName) {
    if (uid == null || uid.isEmpty) return null;
    final live = googleName?.trim() ?? '';
    return live.isNotEmpty
        ? live
        : _store?.getString('google_display_name_v1_$uid');
  }

  static User? get currentUser => FirebaseAuth.instance.currentUser;

  static bool get isGoogleUser => currentUser != null;

  static bool get isGitHubUser {
    return currentUser?.providerData.any(
          (provider) => provider.providerId == 'github.com',
        ) ??
        false;
  }

  static String get displayName {
    final user = currentUser;
    return nameForAccount(user?.uid, user?.displayName) ?? 'Guest';
  }

  static String get firstName {
    return displayName.split(RegExp(r'\s+')).first;
  }

  static String localizeName(String name, Locale locale) {
    return NameLocalizer.localize(name, locale);
  }

  static String get email {
    return currentUser?.email ?? '';
  }

  static String? get photoUrl {
    return currentUser?.photoURL;
  }

  static String? get uid {
    return currentUser?.uid;
  }
}
