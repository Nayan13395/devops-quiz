import 'package:devops_quiz/app_localization_delegates.dart';
import 'package:devops_quiz/l10n/app_localizations.dart';
import 'package:devops_quiz/services/game_vibration_service.dart';
import 'package:devops_quiz/widgets/vibration_settings.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _app({String language = 'en'}) => MaterialApp(
  locale: Locale(language),
  localizationsDelegates: appLocalizationDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: const Scaffold(body: SingleChildScrollView(child: VibrationSettings())),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final platformFeedback = GameVibrationService.hapticFeedback;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  tearDown(() {
    GameVibrationService.hapticFeedback = platformFeedback;
    debugDefaultTargetPlatformOverride = null;
  });

  test('Android correct answers invoke the native vibrator', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    final calls = <MethodCall>[];
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
      const MethodChannel('devops_quiz/game_vibration'),
      (call) async {
        calls.add(call);
        return true;
      },
    );
    addTearDown(
      () => messenger.setMockMethodCallHandler(
        const MethodChannel('devops_quiz/game_vibration'),
        null,
      ),
    );
    await GameVibrationService.vibrateCorrectAnswer();
    expect(calls.single.method, 'vibrate');
    expect(calls.single.arguments, isNull);
  });

  test('iOS correct answers invoke the native vibrator', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    final calls = <MethodCall>[];
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final channel = const MethodChannel('devops_quiz/game_vibration');
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return true;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

    await GameVibrationService.vibrateCorrectAnswer();

    expect(calls.single.method, 'vibrate');
  });

  test('desktop platforms do not invoke the native vibrator', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    var calls = 0;
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final channel = const MethodChannel('devops_quiz/game_vibration');
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls++;
      return true;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

    await GameVibrationService.vibrateCorrectAnswer();

    expect(calls, 0);
  });

  test('vibration preference defaults on and persists changes', () async {
    expect(await GameVibrationService.isEnabled(), isTrue);
    await GameVibrationService.setEnabled(false);
    expect(await GameVibrationService.isEnabled(), isFalse);
    await GameVibrationService.setEnabled(true);
    expect(await GameVibrationService.isEnabled(), isTrue);
  });

  test('correct-answer vibration fires once only when enabled', () async {
    var calls = 0;
    GameVibrationService.hapticFeedback = () async => calls++;

    await GameVibrationService.vibrateCorrectAnswer();
    expect(calls, GameVibrationService.isSupported ? 1 : 0);

    await GameVibrationService.setEnabled(false);
    calls = 0;
    await GameVibrationService.vibrateCorrectAnswer();
    expect(calls, 0);
  });

  testWidgets('vibration setting persists and recreates correctly', (
    tester,
  ) async {
    var pulses = 0;
    GameVibrationService.hapticFeedback = () async => pulses++;
    await GameVibrationService.setEnabled(false);
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();

    final toggle = find.byKey(const ValueKey('settings-vibration'));
    expect(tester.widget<SwitchListTile>(toggle).value, isFalse);

    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(await GameVibrationService.isEnabled(), isTrue);
    expect(pulses, GameVibrationService.isSupported ? 1 : 0);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(await GameVibrationService.isEnabled(), isFalse);
    expect(pulses, GameVibrationService.isSupported ? 1 : 0);
  });

  testWidgets('vibration label exists in every supported locale', (
    tester,
  ) async {
    for (final locale in AppLocalizations.supportedLocales) {
      await tester.pumpWidget(_app(language: locale.languageCode));
      await tester.pumpAndSettle();
      final l10n = await AppLocalizations.delegate.load(locale);
      expect(find.text(l10n.vibration), findsOneWidget);
      expect(find.text(l10n.vibrationDescription), findsOneWidget);
      expect(tester.takeException(), isNull, reason: locale.languageCode);
    }
  });
}
