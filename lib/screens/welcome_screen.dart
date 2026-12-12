import 'dart:async';
import 'dart:math' as math;

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:url_launcher/url_launcher.dart';

import '../l10n/app_localizations.dart';
import '../services/daily_login_bonus_service.dart';
import '../services/developer_celebration_service.dart';
import '../services/festival_calendar_service.dart';
import '../services/festival_launcher_service.dart';
import '../services/github_auth_service.dart';
import '../services/google_auth_service.dart';
import '../services/notification_service.dart';
import '../services/national_day_service.dart';
import '../services/user_profile_service.dart';
import '../services/user_session_service.dart';
import '../widgets/animated_devops_logo.dart';
import '../widgets/ganapati_badge.dart';
import '../widgets/animated_welcome_greeting.dart';
import '../widgets/app_drawer.dart';
import '../widgets/daily_login_bonus_dialog.dart';
import '../widgets/developer_birthday_dialog.dart';
import '../widgets/festival_celebration.dart';
import '../widgets/celebration_country_picker.dart';
import '../widgets/notification_button.dart';
import '../widgets/play_store_badge.dart'; // <-- NEW IMPORT
import 'category_screen.dart';

class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key}) : previewFestivals = null;

  const WelcomeScreen.preview({
    super.key,
    required List<FestivalWindow> festivals,
  }) : previewFestivals = festivals;

  final List<FestivalWindow>? previewFestivals;

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen>
    with WidgetsBindingObserver {
  bool _bonusCheckStarted = false;

  bool _sessionLoading = true;

  bool _hasSelectedLoginMethod = false;

  bool _googleSignInLoading = false;

  WelcomeOAuthProvider? _pendingProvider;

  bool get _signInBusy => _googleSignInLoading || _pendingProvider != null;

  bool get _socialSession => _loginType == 'google' || WelcomeOAuthProvider.supportsSession(_loginType);

  String? _loginType;

  List<FestivalWindow> _activeFestivals = [];
  String? _countryCode;
  List<CelebrationCountry> _countries = const [];

  Timer? _festivalRefreshTimer;

  // =========================================================
  // INIT
  // =========================================================

  @override
  void initState() {
    super.initState();
    if (widget.previewFestivals != null) {
      _sessionLoading = false;
      return;
    }
    WidgetsBinding.instance.addObserver(this);
    _loadCelebrationCountry();
    _scheduleFestivalRefresh();

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await _loadUserSession();

      if (!mounted) return;

      if (NotificationService.isSupported) {
        try {
          await NotificationService.instance.scheduleDailyNotifications();
        } catch (e) {
          debugPrint('Notification scheduling error: $e');
        }
      }

      if (!mounted) return;

      if (_hasSelectedLoginMethod) {
        await _checkDailyLoginBonus();
      }

      await _checkDeveloperBirthday();
    });
  }

  Future<void> _checkDeveloperBirthday() async {
    try {
      final shouldShow = await DeveloperCelebrationService.claimBirthdayPopup(
        DateTime.now(),
      );
      if (!mounted || !shouldShow) return;

      await showDialog<void>(
        context: context,
        builder: (_) =>
            DeveloperBirthdayDialog(onOpenProfile: _openDeveloperProfile),
      );
    } catch (error) {
      debugPrint('Developer birthday celebration could not be shown: $error');
    }
  }

  Future<void> _openDeveloperProfile() async {
    final uri = Uri.parse(DeveloperCelebrationService.linkedInProfileUrl);
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (error) {
      debugPrint('Developer LinkedIn profile could not be opened: $error');
    }
  }

  void _scheduleFestivalRefresh() {
    _festivalRefreshTimer?.cancel();
    final now = DateTime.now();
    final delay = DateTime(now.year, now.month, now.day + 1).difference(now);

    _festivalRefreshTimer = Timer(
      delay.isNegative ? Duration.zero : delay + const Duration(seconds: 1),
      _refreshFestival,
    );
  }

  void _refreshFestival() {
    if (!mounted) return;

    final festivals = FestivalCalendarService.activeWindowsNow(
      countryCode: _countryCode,
    );
    setState(() => _activeFestivals = festivals);
    if (_countries.isNotEmpty) {
      unawaited(FestivalLauncherService.refresh(_countryCode));
    }
    _scheduleFestivalRefresh();
  }

  Future<void> _loadCelebrationCountry() async {
    try {
      final countries = await NationalDayService.load();
      final code = await NationalDayService.selectedCountry();
      if (!mounted) return;
      setState(() {
        _countries = countries;
        _countryCode = code;
      });
      _refreshFestival();
    } catch (error) {
      debugPrint('Celebration country could not be loaded: $error');
    }
  }

  Future<void> _chooseCelebrationCountry() async {
    final selected = await showDialog<String>(
      context: context,
      builder: (_) => CelebrationCountryPicker(
        countries: _countries,
        selectedCode: _countryCode,
      ),
    );
    if (selected == null) return;
    final code = selected.isEmpty ? null : selected;
    await NationalDayService.selectCountry(code);
    if (!mounted) return;
    setState(() => _countryCode = code);
    _refreshFestival();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshFestival();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _festivalRefreshTimer?.cancel();
    super.dispose();
  }

  // =========================================================
  // LOAD USER SESSION
  // =========================================================

  Future<void> _loadUserSession() async {
    try {
      final String? loginType = await UserSessionService.getLoginType();

      if (!mounted) {
        return;
      }

      setState(() {
        _loginType = loginType;

        _hasSelectedLoginMethod = loginType != null;

        _sessionLoading = false;
      });
    } catch (e, stackTrace) {
      debugPrint('User session loading error: $e');

      debugPrintStack(stackTrace: stackTrace);

      if (!mounted) {
        return;
      }

      setState(() {
        _loginType = null;
        _hasSelectedLoginMethod = false;
        _sessionLoading = false;
      });
    }
  }

  // =========================================================
  // DAILY LOGIN BONUS
  // =========================================================

  Future<void> _checkDailyLoginBonus() async {
    if (_bonusCheckStarted) {
      return;
    }

    if (!DailyLoginBonusService.isSignedIn) {
      return;
    }

    _bonusCheckStarted = true;

    try {
      final int? bonus = await DailyLoginBonusService.claimDailyBonus();

      if (!mounted) {
        return;
      }

      if (bonus == null) {
        return;
      }

      await showDailyLoginBonusDialog(context, bonus);
    } catch (e, stackTrace) {
      debugPrint('Daily login bonus error: $e');

      debugPrintStack(stackTrace: stackTrace);
    }
  }

  // =========================================================
  // GOOGLE SIGN IN
  // =========================================================

  Future<void> _continueWithProvider(WelcomeOAuthProvider provider) async {
    if (_signInBusy) return;

    setState(() => _pendingProvider = provider);
    try {
      final User? user = await SocialAuthService.signIn(provider);
      if (!mounted) return;

      if (user == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              SocialAuthService.lastError ?? '${provider.label} Sign-In was cancelled.',
            ),
            duration: const Duration(seconds: 8),
          ),
        );
        return;
      }

      setState(() {
        _loginType = provider.name;
        _hasSelectedLoginMethod = true;
      });

      try {
        await _checkDailyLoginBonus();
      } catch (error) {
        debugPrint('Daily bonus failed after ${provider.label} login: $error');
      }
      if (!mounted) return;

      final l10n = AppLocalizations.of(context)!;
      final displayName = user.displayName?.trim();
      final firstName = (displayName == null || displayName.isEmpty)
          ? l10n.accountWelcomeUser
          : displayName.split(' ').first;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.accountWelcomeUserToast(firstName))),
      );
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const CategoryScreen()),
      );
    } finally {
      if (mounted) setState(() => _pendingProvider = null);
    }
  }

  Future<void> _continueWithGoogle() async {
    if (_signInBusy) {
      return;
    }

    setState(() {
      _googleSignInLoading = true;
    });

    try {
      debugPrint('');
      debugPrint('==============================================');
      debugPrint('WELCOME SCREEN: START GOOGLE SIGN-IN');
      debugPrint('==============================================');

      final User? user = await GoogleAuthService.signInWithGoogle();

      if (!mounted) {
        return;
      }

      if (user == null) {
        debugPrint('WELCOME SCREEN: GoogleAuthService returned NULL user.');

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppLocalizations.of(context)!.accountWelcomeGoogleNoUserReturned,
            ),
            duration: const Duration(seconds: 8),
          ),
        );

        return;
      }

      debugPrint('');
      debugPrint('==============================================');
      debugPrint('WELCOME SCREEN: GOOGLE LOGIN SUCCESSFUL');
      debugPrint('UID: ${user.uid}');
      debugPrint('Email: ${user.email}');
      debugPrint('Display name: ${user.displayName}');
      debugPrint(
        'Providers: '
        '${user.providerData.map((provider) => provider.providerId).join(", ")}',
      );
      debugPrint('==============================================');

      setState(() {
        _loginType = 'google';
        _hasSelectedLoginMethod = true;
      });

      // =====================================================
      // DAILY BONUS
      //
      // IMPORTANT:
      // Failure here must NOT make Google Sign-In look failed.
      // =====================================================

      try {
        await _checkDailyLoginBonus();
      } catch (e, stackTrace) {
        debugPrint('Daily bonus failed after successful Google login: $e');

        debugPrintStack(stackTrace: stackTrace);
      }

      if (!mounted) {
        return;
      }

      // =====================================================
      // USER NAME
      // =====================================================

      final l10n = AppLocalizations.of(context)!;
      String firstName = UserProfileService.firstName.trim();

      if (firstName.isEmpty || firstName == 'Guest') {
        final String displayName = user.displayName?.trim() ?? '';

        if (displayName.isNotEmpty) {
          firstName = displayName.split(' ').first;
        } else {
          firstName = l10n.accountWelcomeUser;
        }
      }

      // =====================================================
      // WELCOME MESSAGE
      // =====================================================

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.accountWelcomeUserToast(firstName))),
      );

      // =====================================================
      // OPEN CATEGORY SCREEN
      // =====================================================

      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const CategoryScreen()),
      );
    }
    // =======================================================
    // FIREBASE AUTHENTICATION ERROR
    // =======================================================
    on FirebaseAuthException catch (e, stackTrace) {
      debugPrint('');
      debugPrint('!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!');
      debugPrint('WELCOME SCREEN: FIREBASE AUTH ERROR');
      debugPrint('ERROR TYPE: ${e.runtimeType}');
      debugPrint('ERROR CODE: ${e.code}');
      debugPrint('ERROR MESSAGE: ${e.message}');
      debugPrint('!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!');

      debugPrintStack(stackTrace: stackTrace);

      if (!mounted) {
        return;
      }

      final l10n = AppLocalizations.of(context)!;
      String message;

      switch (e.code) {
        case 'account-exists-with-different-credential':
          message = l10n.accountWelcomeErrorEmailExists;
          break;

        case 'credential-already-in-use':
          message = l10n.accountWelcomeErrorCredentialInUse;
          break;

        case 'invalid-credential':
          message = l10n.accountWelcomeErrorInvalidCredential;
          break;

        case 'user-disabled':
          message = l10n.accountWelcomeErrorUserDisabled;
          break;

        case 'operation-not-allowed':
          message = l10n.accountWelcomeErrorOperationNotAllowed;
          break;

        case 'network-request-failed':
          message = l10n.accountWelcomeErrorNetwork;
          break;

        case 'too-many-requests':
          message = l10n.accountWelcomeErrorTooManyRequests;
          break;

        default:
          message = l10n.accountWelcomeErrorGoogleSignInFailed(
            e.code,
            e.message ?? l10n.accountWelcomeErrorNoAdditionalInfo,
          );
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message), duration: const Duration(seconds: 12)),
      );
    }
    // =======================================================
    // OTHER GOOGLE SIGN-IN ERROR
    // =======================================================
    catch (e, stackTrace) {
      debugPrint('');
      debugPrint('!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!');
      debugPrint('WELCOME SCREEN: GOOGLE SIGN-IN FAILED');
      debugPrint('ERROR TYPE: ${e.runtimeType}');
      debugPrint('ERROR: $e');
      debugPrint('!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!');

      debugPrintStack(stackTrace: stackTrace);

      if (!mounted) {
        return;
      }

      // Show the REAL error temporarily.
      //
      // Once we identify and fix the problem,
      // this can be changed back to a friendly message.

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(
              context,
            )!.accountWelcomeErrorGoogleSignInGeneric('$e'),
          ),
          duration: const Duration(seconds: 12),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _googleSignInLoading = false;
        });
      }
    }
  }

  // =========================================================
  // CONTINUE AS GUEST
  // =========================================================

  Future<void> _continueAsGuest() async {
    try {
      await UserSessionService.continueAsGuest();

      if (!mounted) {
        return;
      }

      setState(() {
        _loginType = 'guest';
        _hasSelectedLoginMethod = true;
      });

      await _checkDailyLoginBonus();

      if (!mounted) {
        return;
      }

      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const CategoryScreen()),
      );
    } catch (e, stackTrace) {
      debugPrint('Continue as guest error: $e');

      debugPrintStack(stackTrace: stackTrace);

      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(context)!.accountWelcomeErrorContinueAsGuest,
          ),
        ),
      );
    }
  }

  // =========================================================
  // START QUIZ
  // =========================================================

  void _startQuiz() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const CategoryScreen()),
    );
  }

  // =========================================================
  // PERSONALIZED GREETING
  // =========================================================

  Widget _buildGreeting(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    String? greeting;
    if (_socialSession &&
        UserProfileService.currentUser != null) {
      greeting = l10n.hiUser(UserProfileService.firstName);
    } else if (_loginType == 'guest') {
      greeting = l10n.accountWelcomeGreetingGuest;
    }
    return AnimatedWelcomeGreeting(
      greeting: greeting,
      message: l10n.welcomeToDevOpsQuiz,
    );
  }

  // =========================================================
  // LOGIN OPTIONS
  // =========================================================

  Widget _buildLoginOptions(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context)!;

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 380),
      child: Column(
        children: [
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (label, logo, loading, action) in [
                (l10n.accountWelcomeContinueWithGoogle, SvgPicture.asset('assets/images/auth_google.svg', width: 24, height: 24), _googleSignInLoading, _continueWithGoogle),
                for (final method in WelcomeOAuthProvider.offeredProviders)
                  (method == WelcomeOAuthProvider.github ? l10n.accountWelcomeContinueGitHub : 'Continue with ${method.label}', switch (method) {
                    WelcomeOAuthProvider.apple => const Icon(Icons.apple, size: 28),
                    WelcomeOAuthProvider.github => SvgPicture.asset('assets/images/auth_github.svg', width: 24, height: 24),
                    WelcomeOAuthProvider.microsoft => SizedBox.square(dimension: 23, child: Wrap(spacing: 1, runSpacing: 1, children: [
                      for (final color in const [Color(0xfff25022), Color(0xff7fba00), Color(0xff00a4ef), Color(0xffffb900)])
                        SizedBox.square(dimension: 11, child: ColoredBox(color: color)),
                    ], textDirection: TextDirection.ltr)),
                  }, _pendingProvider == method, () => _continueWithProvider(method)),
              ])
                IconButton.outlined(
                  tooltip: label,
                  onPressed: _signInBusy ? null : action,
                  style: IconButton.styleFrom(fixedSize: const Size(54, 48), backgroundColor: Colors.white, foregroundColor: Colors.black, side: BorderSide(color: colorScheme.outlineVariant), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))),
                  icon: loading ? const SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2)) : logo,
                ),
            ],
          ),

          const SizedBox(height: 20),

          // =================================================
          // OR
          // =================================================
          Row(
            children: [
              Expanded(child: Divider(color: colorScheme.outlineVariant)),

              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text(
                  l10n.accountWelcomeOr,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ),

              Expanded(child: Divider(color: colorScheme.outlineVariant)),
            ],
          ),

          const SizedBox(height: 20),

          // =================================================
          // GUEST
          // =================================================
          SizedBox(
            width: double.infinity,
            height: 56,
            child: ElevatedButton.icon(
              onPressed: _signInBusy ? null : _continueAsGuest,
              icon: const Icon(Icons.person_outline_rounded),
              label: Text(
                l10n.accountWelcomeContinueAsGuest,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              style: ElevatedButton.styleFrom(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          ),

          const SizedBox(height: 14),

          Text(
            l10n.accountWelcomeSignInLaterFromProfile,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: colorScheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }

  // =========================================================
  // RETURNING USER
  // =========================================================

  Widget _buildStartQuizButton(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context)!;

    final bool socialUser =
        _socialSession &&
        UserProfileService.currentUser != null;

    return Column(
      children: [
        // ===================================================
        // GOOGLE PROFILE PHOTO
        // ===================================================
        if (socialUser &&
            (_ganapatiActive || UserProfileService.photoUrl != null)) ...[
          if (_ganapatiActive)
            const GanapatiBadge(diameter: 64)
          else
            CircleAvatar(
              radius: 32,
              backgroundColor: colorScheme.surfaceContainerHighest,
              backgroundImage: NetworkImage(UserProfileService.photoUrl!),
            ),

          const SizedBox(height: 16),
        ],

        // ===================================================
        // START QUIZ
        // ===================================================
        SizedBox(
          width: 220,
          height: 55,
          child: ElevatedButton.icon(
            onPressed: _startQuiz,
            icon: const Icon(Icons.play_arrow_rounded),
            label: Text(
              l10n.startQuiz,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
          ),
        ),

        // ===================================================
        // GUEST STATUS
        // ===================================================
        if (_loginType == 'guest') ...[
          const SizedBox(height: 14),

          Text(
            l10n.accountWelcomePlayingAsGuest,
            style: TextStyle(fontSize: 12, color: colorScheme.onSurfaceVariant),
          ),
        ],

        // ===================================================
        // SOCIAL ACCOUNT EMAIL
        // ===================================================
        if (socialUser && UserProfileService.email.isNotEmpty) ...[
          const SizedBox(height: 12),

          Text(
            UserProfileService.email,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: colorScheme.onSurfaceVariant),
          ),
        ],
      ],
    );
  }

  // =========================================================
  // BUILD
  // =========================================================

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      drawer: const AppDrawer(),

      appBar: AppBar(
        title: Text(l10n.appName),
        actions: [
          IconButton(
            tooltip: _countryCode == null
                ? l10n.accountWelcomeCountryRegion
                : l10n.accountWelcomeCountryRegionSelected(_countryCode!),
            onPressed: _countries.isEmpty ? null : _chooseCelebrationCountry,
            icon: const Icon(Icons.public_rounded),
          ),
          if (NotificationService.isSupported)
            const Padding(
              padding: EdgeInsets.only(right: 14),
              child: Center(child: NotificationButton()),
            ),
        ],
      ),

      body: Stack(
        children: [
          for (final festival in widget.previewFestivals ?? _activeFestivals)
            if (festival.kind != FestivalKind.ganapati)
              Positioned.fill(
                child: SafeArea(
                  top: false,
                  left: false,
                  right: false,
                  child: FestivalCelebration(
                    key: ValueKey(
                      '${festival.kind}-${festival.label}-${festival.countryCode}',
                    ),
                    window: festival,
                  ),
                ),
              ),
          LayoutBuilder(
            builder: (context, constraints) {
              // Only show side panels on Web when window is wide enough
              final bool isWide = kIsWeb && constraints.maxWidth >= 1100;

              if (!isWide) {
                return Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 24,
                    ),
                    child: _buildCenterColumn(context),
                  ),
                );
              }

              // Wide web layout with 3 columns
              return Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: _buildFeaturesPanel(context)),
                  Expanded(
                    flex: 2,
                    child: Center(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 24,
                        ),
                        child: _buildCenterColumn(context),
                      ),
                    ),
                  ),
                  Expanded(child: _buildPlayStorePanel(context)),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  // =========================================================
  // CENTER COLUMN (Your original content)
  // =========================================================

  bool get _ganapatiActive => (widget.previewFestivals ?? _activeFestivals).any(
    (window) => window.kind == FestivalKind.ganapati,
  );

  Widget _buildCenterColumn(BuildContext context) {
    final screenWidth = MediaQuery.sizeOf(context).width;
    final isDesktop = kIsWeb
        ? screenWidth >= 1100
        : switch (Theme.of(context).platform) {
            TargetPlatform.windows ||
            TargetPlatform.macOS ||
            TargetPlatform.linux => true,
            _ => false,
          };
    final logoWidth = math.min(screenWidth * 0.98, isDesktop ? 420.0 : 720.0);

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 720),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          // =============================================
          // LOGO
          // =============================================
          AnimatedDevOpsLogo(
            width: logoWidth,
            showSpectacleArms: (widget.previewFestivals ?? _activeFestivals)
                .any(
                  (festival) =>
                      festival.kind == FestivalKind.peace &&
                      festival.label == 'Gandhi Jayanti',
                ),
          ),

          if (_ganapatiActive)
            GanapatiBadge(
              diameter: (logoWidth * .24).clamp(64.0, 116.0).toDouble(),
            ),

          const SizedBox(height: 25),

          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Column(
                children: [
                  // =============================================
                  // APP NAME
                  // =============================================
                  Text(
                    AppLocalizations.of(context)!.appName,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 30,
                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  const SizedBox(height: 16),

                  // =============================================
                  // GREETING
                  // =============================================
                  _buildGreeting(context),

                  const SizedBox(height: 35),

                  // =============================================
                  // SESSION
                  // =============================================
                  if (_sessionLoading)
                    const SizedBox(
                      height: 56,
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (!_hasSelectedLoginMethod)
                    _buildLoginOptions(context)
                  else
                    _buildStartQuizButton(context),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // =========================================================
  // LEFT PANEL (Features)
  // =========================================================

  Widget _buildFeaturesPanel(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Padding(
      padding: const EdgeInsets.all(32),
      child: Card(
        elevation: 4,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.accountWelcomeWhyDevOpsQuiz,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 16),
              _FeatureRow(
                icon: Icons.quiz_rounded,
                text: l10n.accountWelcomeFeatureQuestions,
              ),
              _FeatureRow(
                icon: Icons.translate_rounded,
                text: l10n.accountWelcomeFeatureLanguages,
              ),
              _FeatureRow(
                icon: Icons.local_fire_department_rounded,
                text: l10n.accountWelcomeFeatureStreaks,
              ),
              _FeatureRow(
                icon: Icons.emoji_events_rounded,
                text: l10n.accountWelcomeFeatureGames,
              ),
              _FeatureRow(
                icon: Icons.cloud_rounded,
                text: l10n.accountWelcomeFeatureCloud,
              ),
              _FeatureRow(
                icon: Icons.star_rounded,
                text: l10n.accountWelcomeFeatureRewards,
              ),
            ],
          ),
        ),
      ),
    );
  }

  // =========================================================
  // RIGHT PANEL (Play Store Promo)
  // =========================================================

  Widget _buildPlayStorePanel(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Padding(
      padding: const EdgeInsets.all(32),
      child: Card(
        elevation: 4,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.phone_android_rounded,
                size: 56,
                color: Theme.of(context).colorScheme.primary,
              ),
              const SizedBox(height: 12),
              Text(
                l10n.accountWelcomePracticeOnTheGo,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                l10n.accountWelcomeInstallAndroidPromo,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 24),
              const PlayStoreBadge(),
            ],
          ),
        ),
      ),
    );
  }
}

// ============================================================
// FEATURE ROW HELPER
// ============================================================

class _FeatureRow extends StatelessWidget {
  final IconData icon;
  final String text;

  const _FeatureRow({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Icon(icon, size: 22, color: Theme.of(context).colorScheme.primary),
          const SizedBox(width: 12),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 16))),
        ],
      ),
    );
  }
}
