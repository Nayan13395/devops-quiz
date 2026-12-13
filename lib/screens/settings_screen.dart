import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../widgets/ganapati_badge.dart';
import 'package:provider/provider.dart';
import '../services/account_preferences.dart';

import '../language_provider.dart';
import '../theme_provider.dart';
import '../font_provider.dart';
import '../l10n/app_localizations.dart';
import '../l10n/achievement_localizations.dart';
import '../widgets/sound_settings.dart';
import '../widgets/vibration_settings.dart';
import '../widgets/notification_settings.dart';
import '../services/certificate_service.dart';
import '../services/font_service.dart';
import '../services/github_auth_service.dart';
import '../services/google_auth_service.dart';
import '../services/notification_service.dart';
import '../services/point_service.dart';
import '../services/quiz_timer_service.dart';
import '../services/user_profile_service.dart';
import '../services/user_session_service.dart';
import '../services/entitlement_service.dart';
import 'font_screen.dart';
import 'theme_screen.dart';
import 'saved_data_screen.dart';
import 'welcome_screen.dart';
import 'category_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _isLoading = true;
  String? _loginType;
  String _userName = 'User';
  String _userEmail = '';
  String? _userPhoto;
  int _quizTimerSeconds = QuizTimerService.defaultSeconds;
  bool _loadingQuizTimer = true;
  Set<String> _linkedProviders = {};
  bool _canRecover = false;

  @override
  void initState() {
    super.initState();
    _loadUserData();
  }

  Future<void> _loadUserData() async {
    try {
      final type = await UserSessionService.getLoginType();
      final quizTimerSeconds = await QuizTimerService.getSeconds();
      final progress = await AccountPreferences.getInstance();
      if (!mounted) return;
      _loginType = type;

      setState(() {
        if (type == 'google' || WelcomeOAuthProvider.supportsSession(type)) {
          _linkedProviders =
              UserProfileService.currentUser?.providerData
                  .map((info) => info.providerId)
                  .toSet() ??
              {};
          _canRecover =
              _linkedProviders.contains('google.com') &&
              progress.hasLegacyProgress(UserProfileService.uid ?? '');
        }
        _userName =
            (type == 'google' || WelcomeOAuthProvider.supportsSession(type)) &&
                UserProfileService.currentUser != null &&
                UserProfileService.firstName.isNotEmpty
            ? UserProfileService.firstName
            : '';
        _userEmail =
            (type == 'google' || WelcomeOAuthProvider.supportsSession(type)) &&
                UserProfileService.email.isNotEmpty
            ? UserProfileService.email
            : '';

        // Safely load photo URL, ensuring it's not an empty string
        _userPhoto =
            (type == 'google' || WelcomeOAuthProvider.supportsSession(type)) &&
                UserProfileService.photoUrl?.isNotEmpty == true
            ? UserProfileService.photoUrl
            : null;

        _isLoading = false;
        _quizTimerSeconds = quizTimerSeconds;
        _loadingQuizTimer = false;
      });
    } catch (e) {
      debugPrint('Error loading user data: $e');
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _loadingQuizTimer = false;
      });
    }
  }

  // =========================================================
  // CONNECT GOOGLE ACCOUNT (For Guests)
  // =========================================================

  Future<void> _connectGoogleAccount() async {
    setState(() => _isLoading = true);

    try {
      final User? user = await GoogleAuthService.signInWithGoogle();

      if (!mounted) return;

      if (user != null) {
        final localizations = AppLocalizations.of(context)!;
        setState(() {
          _loginType = 'google';

          // Prefer UserProfileService, fallback to Firebase user object
          _userName =
              UserProfileService.isGoogleUser &&
                  UserProfileService.firstName.isNotEmpty
              ? UserProfileService.firstName
              : (user.displayName?.split(' ').first ?? '');

          _userEmail = UserProfileService.email.isNotEmpty
              ? UserProfileService.email
              : (user.email ?? '');

          // Robust photo URL check (handles null and empty strings)
          _userPhoto = UserProfileService.photoUrl?.isNotEmpty == true
              ? UserProfileService.photoUrl
              : (user.photoURL?.isNotEmpty == true ? user.photoURL : null);

          _isLoading = false;
        });

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(localizations.accountWelcomeGoogleConnected),
            backgroundColor: Colors.green,
          ),
        );
      } else {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppLocalizations.of(context)!.accountWelcomeSignInCancelled,
            ),
          ),
        );
      }
    } catch (e) {
      setState(() => _isLoading = false);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(context)!.accountWelcomeConnectFailed('$e'),
          ),
        ),
      );
    }
  }

  // =========================================================
  // CONNECT GITHUB ACCOUNT (For Guests)
  // =========================================================

  Future<void> _connectGitHubAccount() async {
    setState(() => _isLoading = true);

    try {
      final User? user = await GitHubAuthService.signInWithGitHub();
      if (!mounted) return;

      if (user != null) {
        setState(() {
          _loginType = 'github';
          _userName =
              user.displayName?.split(' ').first ??
              UserProfileService.firstName;
          _userEmail = user.email ?? '';
          _userPhoto = user.photoURL;
          _isLoading = false;
        });

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppLocalizations.of(context)!.accountWelcomeGitHubConnected,
            ),
            backgroundColor: Colors.green,
          ),
        );
      } else {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              GitHubAuthService.lastError ??
                  AppLocalizations.of(context)!.settingsGitHubSignInCancelled,
            ),
          ),
        );
      }
    } catch (error) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(context)!.settingsUnableGitHub('$error'),
          ),
        ),
      );
    }
  }

  // =========================================================
  // SIGN OUT (For Google Users)
  // =========================================================

  Future<void> _recoverProgress() async {
    final user = UserProfileService.currentUser;
    if (user == null ||
        !user.providerData.any((info) => info.providerId == 'google.com')) {
      return;
    }
    final confirmed = await _showConfirmDialog(
      title: AppLocalizations.of(context)!.settingsRecoverProgressTitle,
      message: AppLocalizations.of(
        context,
      )!.settingsRecoverProgressMessage(user.email ?? 'your Google account'),
      confirmText: AppLocalizations.of(context)!.settingsRecoverProgress,
      isDestructive: false,
    );
    if (!confirmed || !mounted) return;
    setState(() => _isLoading = true);
    try {
      final restored = await (await AccountPreferences.getInstance())
          .recoverLegacy(user.uid);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              restored
                  ? AppLocalizations.of(context)!.settingsProgressRecovered
                  : AppLocalizations.of(context)!.settingsNoUnclaimedProgress,
            ),
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppLocalizations.of(context)!.settingsRecoveryDidNotFinish,
            ),
          ),
        );
      }
    } finally {
      if (mounted) await _loadUserData();
    }
  }

  Future<void> _signOut() async {
    final localizations = AppLocalizations.of(context)!;
    final bool confirm = await _showConfirmDialog(
      title: localizations.accountWelcomeSignOutTitle,
      message: localizations.accountWelcomeSignOutMessage,
      confirmText: localizations.accountWelcomeSignOut,
      isDestructive: false,
    );

    if (!confirm || !mounted) return;

    setState(() => _isLoading = true);

    try {
      if (WelcomeOAuthProvider.supportsSession(_loginType)) {
        await SocialAuthService.signOut();
      } else {
        await GoogleAuthService.signOut();
      }
      await UserSessionService.clearSession();

      if (!mounted) return;

      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const WelcomeScreen()),
        (route) => false,
      );
    } catch (e) {
      setState(() => _isLoading = false);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(context)!.accountWelcomeSignOutFailed('$e'),
          ),
        ),
      );
    }
  }

  Future<void> _linkProvider(AuthProvider provider, String label) async {
    setState(() => _isLoading = true);
    try {
      await SocialAuthService.linkToCurrentAccount(provider);
      if (!mounted) return;
      setState(() => _linkedProviders.add(provider.providerId));
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(context)!.settingsProviderLinked(label),
          ),
        ),
      );
    } on FirebaseAuthException catch (error) {
      if (!mounted) return;
      final message = switch (error.code) {
        'credential-already-in-use' || 'email-already-in-use' =>
          AppLocalizations.of(context)!.settingsProviderAlreadyUsed,
        'operation-not-allowed' => AppLocalizations.of(
          context,
        )!.settingsProviderNotEnabled(label),
        _ => AppLocalizations.of(context)!.settingsCouldNotLinkProvider(label),
      };
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppLocalizations.of(context)!.settingsSignInBeforeLinking,
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // =========================================================
  // RESET APP DATA
  // =========================================================

  Future<void> _resetApp() async {
    final localizations = AppLocalizations.of(context)!;
    final bool confirm = await _showConfirmDialog(
      title: localizations.accountWelcomeResetAppTitle,
      message: localizations.accountWelcomeResetAppMessage,
      confirmText: localizations.accountWelcomeResetEverything,
      isDestructive: true,
    );

    if (!confirm || !mounted) return;

    setState(() => _isLoading = true);

    try {
      // 1. Clear ALL local AccountPreferences data
      final prefs = await AccountPreferences.getInstance();
      await prefs.clear();

      // 2. Sign out from Firebase/Google
      if (WelcomeOAuthProvider.supportsSession(_loginType)) {
        await SocialAuthService.signOut();
      } else {
        await GoogleAuthService.signOut();
      }

      // 3. Clear local session
      await UserSessionService.clearSession();

      if (!mounted) return;

      // 4. Return to Welcome Screen
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const WelcomeScreen()),
        (route) => false,
      );
    } catch (e) {
      setState(() => _isLoading = false);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(context)!.accountWelcomeResetFailed('$e'),
          ),
        ),
      );
    }
  }

  // =========================================================
  // CONFIRMATION DIALOG HELPER
  // =========================================================

  Future<bool> _showConfirmDialog({
    required String title,
    required String message,
    required String confirmText,
    required bool isDestructive,
  }) async {
    final cancelText = AppLocalizations.of(context)!.accountWelcomeCancel;
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        icon: Icon(
          isDestructive ? Icons.warning_amber_rounded : Icons.logout_rounded,
          color: isDestructive
              ? Colors.red
              : Theme.of(context).colorScheme.primary,
          size: 40,
        ),
        title: Text(title, textAlign: TextAlign.center),
        content: Text(message, textAlign: TextAlign.center),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(cancelText),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(
              backgroundColor: isDestructive ? Colors.red : null,
            ),
            child: Text(confirmText),
          ),
        ],
      ),
    );

    return result ?? false;
  }

  Future<void> _showCouponDialog() async {
    final l10n = AppLocalizations.of(context)!;
    final controller = TextEditingController();
    final code = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.couponCode),
        content: TextField(
          key: const ValueKey('coupon-code-input'),
          controller: controller,
          textCapitalization: TextCapitalization.characters,
          autocorrect: false,
          decoration: InputDecoration(labelText: l10n.couponCodeHint),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(l10n.accountWelcomeCancel),
          ),
          FilledButton(
            key: const ValueKey('coupon-redeem-button'),
            onPressed: () => Navigator.pop(dialogContext, controller.text),
            child: Text(l10n.couponCode),
          ),
        ],
      ),
    );
    controller.dispose();
    if (code == null || !mounted) return;

    final result = await EntitlementService.redeem(code);
    if (!mounted) return;
    if (result == CouponRedeemResult.success) {
      PointService.changes.value++;
    }
    final message = switch (result) {
      CouponRedeemResult.success => l10n.couponRedeemed,
      CouponRedeemResult.invalid => l10n.couponInvalid,
      CouponRedeemResult.alreadyRedeemed => l10n.couponAlreadyRedeemed,
      CouponRedeemResult.throttled => l10n.couponThrottled,
    };
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  // =========================================================
  // BUILD
  // =========================================================

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context)!;
    final colorScheme = Theme.of(context).colorScheme;

    if (_isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final bool isGuest = _loginType == 'guest';
    final bool isConnectedAccount =
        _loginType == 'google' ||
        WelcomeOAuthProvider.supportsSession(_loginType);

    return Scaffold(
      appBar: AppBar(title: Text(localizations.settings)),
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: 10),
        children: [
          // ============================================
          // ACCOUNT CARD
          // ============================================
          Card(
            margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            elevation: 2,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  FestivalProfilePhoto(
                    enabled: isConnectedAccount,
                    diameter: 80,
                    child: CircleAvatar(
                      radius: 40,
                      backgroundColor: colorScheme.primaryContainer,
                      // Strict check: must be Google user AND have a non-null, non-empty photo URL
                      backgroundImage:
                          (isConnectedAccount &&
                              _userPhoto != null &&
                              _userPhoto!.isNotEmpty)
                          ? NetworkImage(_userPhoto!)
                          : null,
                      // Show default icon if Guest, or if photo is null/empty
                      child:
                          (isGuest || _userPhoto == null || _userPhoto!.isEmpty)
                          ? Icon(
                              Icons.person_rounded,
                              size: 40,
                              color: colorScheme.primary,
                            )
                          : null,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    isGuest
                        ? localizations.accountWelcomeGuest
                        : (_userName.isNotEmpty && _userName != 'User'
                              ? UserProfileService.localizeName(
                                  _userName,
                                  Localizations.localeOf(context),
                                )
                              : localizations.accountWelcomeUser),
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    isGuest
                        ? localizations.accountWelcomePlayingAsGuest
                        : _userEmail,
                    style: TextStyle(
                      color: colorScheme.onSurfaceVariant,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Dynamic Button based on login type
                  if (isGuest)
                    Column(
                      children: [
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            onPressed: _connectGoogleAccount,
                            icon: const Text(
                              'G',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                              ),
                            ),
                            label: Text(
                              localizations.accountWelcomeConnectGoogleAccount,
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            onPressed: _connectGitHubAccount,
                            icon: const Icon(Icons.code_rounded),
                            label: Text(
                              localizations.accountWelcomeConnectGitHub,
                            ),
                          ),
                        ),
                      ],
                    )
                  else if (isConnectedAccount) ...[
                    if (_canRecover)
                      OutlinedButton.icon(
                        onPressed: _recoverProgress,
                        icon: const Icon(Icons.restore),
                        label: Text(
                          AppLocalizations.of(context)!.settingsRecoverProgress,
                        ),
                      ),
                    for (final (label, provider) in [
                      ('Google', GoogleAuthProvider()),
                      for (final method
                          in WelcomeOAuthProvider.offeredProviders)
                        (method.label, method.create()),
                    ])
                      if (!_linkedProviders.contains(provider.providerId))
                        TextButton.icon(
                          icon: const Icon(Icons.link),
                          label: Text(
                            AppLocalizations.of(
                              context,
                            )!.settingsLinkProvider(label),
                          ),
                          onPressed: () => _linkProvider(provider, label),
                        ),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: _signOut,
                        icon: const Icon(Icons.logout_rounded),
                        label: Text(localizations.accountWelcomeSignOut),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.red,
                          side: const BorderSide(color: Colors.red),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),

          const SizedBox(height: 16),

          // ============================================
          // PREFERENCES CARD (Language & Theme)
          // ============================================
          Card(
            margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            elevation: 2,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              children: [
                Consumer<LanguageProvider>(
                  builder: (context, languageProvider, child) {
                    return ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 6,
                      ),
                      leading: const Icon(Icons.language, size: 28),
                      title: Text(
                        localizations.language,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: Text(
                        _getLanguageName(context, languageProvider),
                      ),
                      trailing: const Icon(Icons.arrow_forward_ios, size: 18),
                      onTap: () => _showLanguageDialog(context),
                    );
                  },
                ),
                const Divider(height: 1),
                Consumer<ThemeProvider>(
                  builder: (context, themeProvider, child) {
                    return ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 6,
                      ),
                      leading: const Icon(Icons.palette_outlined, size: 28),
                      title: Text(
                        localizations.themes,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: Text(
                        themeDisplayName(context, themeProvider.currentTheme),
                      ),
                      trailing: const Icon(Icons.arrow_forward_ios, size: 18),
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const ThemeScreen(),
                          ),
                        );
                      },
                    );
                  },
                ),
                const Divider(height: 1),
                ListTile(
                  key: const ValueKey('settings-coupon-code'),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 6,
                  ),
                  leading: const Icon(Icons.local_offer_outlined, size: 28),
                  title: Text(
                    localizations.couponCode,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  trailing: const Icon(Icons.arrow_forward_ios, size: 18),
                  onTap: _showCouponDialog,
                ),
                const Divider(height: 1),
                Builder(
                  builder: (context) {
                    final fontProvider = Provider.of<FontProvider?>(context);
                    if (fontProvider == null) return const SizedBox.shrink();
                    final font = fontProvider.selectedFont;
                    return ListTile(
                      key: const ValueKey('settings-change-font'),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 6,
                      ),
                      leading: const Icon(
                        Icons.font_download_outlined,
                        size: 28,
                      ),
                      title: Text(
                        localizations.fontSettingsTitle,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: Text(
                        font.label(localizations),
                        style: FontService.previewStyle(context, font),
                      ),
                      trailing: const Icon(Icons.arrow_forward_ios, size: 18),
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const FontScreen()),
                      ),
                    );
                  },
                ),
                const Divider(height: 1),
                ListTile(
                  key: const ValueKey('settings-quiz-timer'),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 6,
                  ),
                  leading: const Icon(Icons.timer_outlined, size: 28),
                  title: Text(
                    localizations.quizTimerSetting,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  subtitle: Text(
                    _loadingQuizTimer
                        ? localizations.quizTimerLoading
                        : _quizTimerSeconds == QuizTimerService.disabled
                        ? localizations.quizTimerOff
                        : localizations.gameUiSeconds(
                            _quizTimerSeconds.toString(),
                          ),
                  ),
                  trailing: const Icon(Icons.arrow_forward_ios, size: 18),
                  enabled: !_loadingQuizTimer,
                  onTap: _showQuizTimerDialog,
                ),
                const Divider(height: 1),
                const SoundSettings(),
                const Divider(height: 1),
                const VibrationSettings(),
                if (NotificationService.isSupported) ...[
                  const Divider(height: 1),
                  const NotificationSettings(),
                ],
              ],
            ),
          ),

          const SizedBox(height: 16),

          // ============================================
          // DATA MANAGEMENT CARD
          // ============================================
          Card(
            margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            elevation: 2,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              children: [
                ListTile(
                  key: const ValueKey('settings-app-tour'),
                  leading: const Icon(Icons.help_outline_rounded, size: 28),
                  title: Text(localizations.appTour),
                  trailing: const Icon(Icons.arrow_forward_ios, size: 18),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const CategoryScreen(replayTour: true),
                    ),
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  key: const ValueKey('settings-save-data'),
                  leading: const Icon(Icons.bookmarks_outlined, size: 28),
                  title: Text(localizations.saveData),
                  trailing: const Icon(Icons.arrow_forward_ios, size: 18),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const SavedDataScreen()),
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 6,
                  ),
                  leading: const Icon(
                    Icons.delete_forever_rounded,
                    color: Colors.red,
                    size: 28,
                  ),
                  title: Text(
                    localizations.accountWelcomeResetAppData,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      color: Colors.red,
                    ),
                  ),
                  subtitle: Text(
                    localizations.accountWelcomeResetAppDataSubtitle,
                  ),
                  trailing: const Icon(
                    Icons.arrow_forward_ios,
                    size: 18,
                    color: Colors.red,
                  ),
                  onTap: _resetApp,
                ),
              ],
            ),
          ),

          const SizedBox(height: 24),
          Text(
            localizations.accountWelcomeFooter,
            textAlign: TextAlign.center,
            style: TextStyle(color: colorScheme.onSurfaceVariant, fontSize: 12),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  // ================================================
  // CURRENT LANGUAGE
  // ================================================

  String _getLanguageName(BuildContext context, LanguageProvider provider) {
    return LanguageProvider.languageFor(
      provider.locale.languageCode,
    ).nativeName;
  }

  Future<void> _showQuizTimerDialog() async {
    int selected = _quizTimerSeconds;
    final localizations = AppLocalizations.of(context)!;
    final totalPoints = await PointService.getTotalPoints();
    final certificateCount = await CertificateService.certificateCount();
    if (!mounted) return;

    String? unlockHint(int seconds) {
      if (seconds == QuizTimerService.disabled) {
        return localizations.quizTimerUnlockOff;
      }
      if (seconds == 45) return localizations.quizTimerUnlock45;
      if (seconds == 60) return localizations.quizTimerUnlock60;
      return null;
    }

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (dialogContext, setDialogState) {
            return AlertDialog(
              title: Text(localizations.quizTimerSetting),
              content: SizedBox(
                width: double.maxFinite,
                child: RadioGroup<int>(
                  groupValue: selected,
                  onChanged: (value) {
                    if (value != null &&
                        QuizTimerService.isChoiceUnlockedWith(
                          seconds: value,
                          totalPoints: totalPoints,
                          certificateCount: certificateCount,
                        )) {
                      setDialogState(() => selected = value);
                    }
                  },
                  child: ListView(
                    shrinkWrap: true,
                    children: [
                      for (final seconds in QuizTimerService.choices)
                        Builder(
                          builder: (context) {
                            final unlocked =
                                QuizTimerService.isChoiceUnlockedWith(
                                  seconds: seconds,
                                  totalPoints: totalPoints,
                                  certificateCount: certificateCount,
                                );
                            final hint = unlocked ? null : unlockHint(seconds);
                            return RadioListTile<int>(
                              value: seconds,
                              enabled: unlocked,
                              secondary: unlocked
                                  ? null
                                  : const Icon(Icons.lock_outline),
                              title: Text(
                                seconds == QuizTimerService.disabled
                                    ? localizations.quizTimerOff
                                    : localizations.gameUiSeconds(
                                        seconds.toString(),
                                      ),
                              ),
                              subtitle: hint == null ? null : Text(hint),
                            );
                          },
                        ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: Text(localizations.accountWelcomeCancel),
                ),
                FilledButton(
                  onPressed: () async {
                    try {
                      await QuizTimerService.setSeconds(selected);
                      if (!mounted) return;
                      setState(() => _quizTimerSeconds = selected);
                      if (dialogContext.mounted) {
                        Navigator.pop(dialogContext);
                      }
                    } catch (error) {
                      debugPrint(
                        'Quiz timer setting could not be saved: $error',
                      );
                      if (!mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(localizations.quizTimerSaveFailed),
                        ),
                      );
                    }
                  },
                  child: Text(localizations.quizTimerSave),
                ),
              ],
            );
          },
        );
      },
    );
  }

  // ================================================
  // LANGUAGE SELECTION DIALOG
  // ================================================

  void _showLanguageDialog(BuildContext context) {
    final localizations = AppLocalizations.of(context)!;
    final currentLanguage = context
        .read<LanguageProvider>()
        .locale
        .languageCode;

    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text(localizations.selectLanguage),
          contentPadding: const EdgeInsets.only(top: 12, bottom: 12),
          content: SizedBox(
            width: double.maxFinite,
            child: RadioGroup<String>(
              groupValue: currentLanguage,
              onChanged: (value) async {
                if (value == null || !LanguageProvider.isUiAvailable(value)) {
                  return;
                }
                await context.read<LanguageProvider>().changeLanguage(value);
                if (NotificationService.isSupported) {
                  await NotificationService.instance.scheduleDailyNotifications(
                    languageCode: value,
                  );
                }
                if (!dialogContext.mounted) return;
                Navigator.pop(dialogContext);
              },
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final language in LanguageProvider.languages)
                    RadioListTile<String>(
                      value: language.code,
                      enabled: LanguageProvider.isUiAvailable(language.code),
                      title: Text(language.nativeName),
                      subtitle: LanguageProvider.isUiAvailable(language.code)
                          ? null
                          : Text(
                              localizations
                                  .accountWelcomeTranslationNotAvailable,
                            ),
                      secondary: Text(
                        language.flag,
                        style: const TextStyle(fontSize: 24),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
