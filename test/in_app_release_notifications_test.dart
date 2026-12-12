import 'dart:async';

import 'package:devops_quiz/app_localization_delegates.dart';
import 'package:devops_quiz/l10n/app_localizations.dart';
import 'package:devops_quiz/l10n/notification_localizations.dart';
import 'package:devops_quiz/services/in_app_notification_service.dart';
import 'package:devops_quiz/services/notification_service.dart';
import 'package:devops_quiz/services/whats_new_service.dart';
import 'package:devops_quiz/widgets/notification_button.dart';
import 'package:devops_quiz/widgets/notification_settings.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _notificationChannel = MethodChannel(
  'dexterous.com/flutter/local_notifications',
);

Future<Object?> _notificationResponse(MethodCall call) async {
  if (call.method == 'initialize' ||
      call.method == 'requestNotificationsPermission' ||
      call.method == 'requestPermissions') {
    return true;
  }
  if (call.method == 'pendingNotificationRequests') return <Object>[];
  return null;
}

Widget _notificationSettingsApp(Locale locale) => MaterialApp(
  locale: locale,
  supportedLocales: AppLocalizations.supportedLocales,
  localizationsDelegates: appLocalizationDelegates,
  home: const Scaffold(
    body: SingleChildScrollView(child: NotificationSettings()),
  ),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    test(
      'notification preference re-enables daily alerts on ${platform.name}',
      () async {
        if (kIsWeb) return;
        final previousPlatform = debugDefaultTargetPlatformOverride;
        debugDefaultTargetPlatformOverride = platform;
        if (platform == TargetPlatform.android) {
          AndroidFlutterLocalNotificationsPlugin.registerWith();
        } else {
          IOSFlutterLocalNotificationsPlugin.registerWith();
        }
        SharedPreferences.setMockInitialValues({
          NotificationService.enabledPreferenceKey: false,
        });
        final calls = <MethodCall>[];
        final messenger =
            TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
        messenger.setMockMethodCallHandler(_notificationChannel, (call) async {
          calls.add(call);
          return _notificationResponse(call);
        });
        const timezoneChannel = MethodChannel('flutter_timezone');
        messenger.setMockMethodCallHandler(
          timezoneChannel,
          (_) async => 'Etc/UTC',
        );
        addTearDown(() async {
          await NotificationService.instance.setEnabled(false);
          messenger.setMockMethodCallHandler(_notificationChannel, null);
          messenger.setMockMethodCallHandler(timezoneChannel, null);
          debugDefaultTargetPlatformOverride = previousPlatform;
        });
        await NotificationService.instance.setEnabled(true);
        expect(await NotificationService.instance.isEnabled(), isTrue);
        expect(calls.map((call) => call.method), contains('initialize'));
        expect(
          calls
              .where((call) => call.method == 'zonedSchedule')
              .map((call) => (call.arguments as Map)['id']),
          containsAll([1, 2, 3]),
        );
        await NotificationService.instance.setEnabled(false);
        expect(calls.last.method, 'cancelAll');
      },
    );
  }

  test(
    'notification preference cancels an in-flight daily schedule last',
    () async {
      if (kIsWeb) return;
      final previousPlatform = debugDefaultTargetPlatformOverride;
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      AndroidFlutterLocalNotificationsPlugin.registerWith();
      SharedPreferences.setMockInitialValues({});
      final calls = <String>[];
      final schedulingStarted = Completer<void>();
      final releaseSchedule = Completer<void>();
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(_notificationChannel, (call) async {
        calls.add(call.method);
        if (call.method == 'zonedSchedule' && !schedulingStarted.isCompleted) {
          schedulingStarted.complete();
          await releaseSchedule.future;
        }
        return _notificationResponse(call);
      });
      addTearDown(() {
        messenger.setMockMethodCallHandler(_notificationChannel, null);
        debugDefaultTargetPlatformOverride = previousPlatform;
      });
      final scheduled = NotificationService.instance
          .scheduleDailyNotifications();
      await schedulingStarted.future;
      final disabled = NotificationService.instance.setEnabled(false);
      releaseSchedule.complete();
      await Future.wait([scheduled, disabled]);
      expect(await NotificationService.instance.isEnabled(), isFalse);
      expect(calls.last, 'cancelAll');
    },
  );

  testWidgets('notification setting is visible only on native mobile', (
    tester,
  ) async {
    final previousPlatform = debugDefaultTargetPlatformOverride;
    SharedPreferences.setMockInitialValues({});
    try {
      for (final platform in TargetPlatform.values) {
        debugDefaultTargetPlatformOverride = platform;
        await tester.pumpWidget(_notificationSettingsApp(const Locale('en')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('settings-notifications')),
          NotificationService.isSupported ? findsOneWidget : findsNothing,
          reason: platform.name,
        );
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
      }
    } finally {
      debugDefaultTargetPlatformOverride = previousPlatform;
    }
  });

  testWidgets('notification setting localizes and restores disabled state', (
    tester,
  ) async {
    if (kIsWeb) return;
    final previousPlatform = debugDefaultTargetPlatformOverride;
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    AndroidFlutterLocalNotificationsPlugin.registerWith();
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
      _notificationChannel,
      _notificationResponse,
    );
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 568);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    try {
      for (final locale in AppLocalizations.supportedLocales) {
        SharedPreferences.setMockInitialValues({});
        final l10n = lookupAppLocalizations(locale);
        await tester.pumpWidget(_notificationSettingsApp(locale));
        await tester.pumpAndSettle();
        expect(find.text(l10n.notificationSettingTitle), findsOneWidget);
        expect(find.text(l10n.notificationSettingDescription), findsOneWidget);
        final toggle = find.byKey(const ValueKey('settings-notifications'));
        expect(tester.widget<SwitchListTile>(toggle).value, isTrue);
        await tester.tap(toggle);
        await tester.pumpAndSettle();
        expect(tester.widget<SwitchListTile>(toggle).value, isFalse);
        expect(await NotificationService.instance.isEnabled(), isFalse);
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
        await tester.pumpWidget(_notificationSettingsApp(locale));
        await tester.pumpAndSettle();
        expect(tester.widget<SwitchListTile>(toggle).value, isFalse);
        expect(tester.takeException(), isNull, reason: locale.languageCode);
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
      }
    } finally {
      messenger.setMockMethodCallHandler(_notificationChannel, null);
      debugDefaultTargetPlatformOverride = previousPlatform;
    }
  });

  testWidgets(
    'notification setting reports cancellation errors and allows retry',
    (tester) async {
      if (kIsWeb) return;
      final previousPlatform = debugDefaultTargetPlatformOverride;
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      AndroidFlutterLocalNotificationsPlugin.registerWith();
      SharedPreferences.setMockInitialValues({});
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      bool fail = true;
      messenger.setMockMethodCallHandler(_notificationChannel, (call) async {
        if (call.method == 'cancelAll' && fail) {
          throw PlatformException(code: 'cancel_failed');
        }
        return _notificationResponse(call);
      });
      try {
        await tester.pumpWidget(_notificationSettingsApp(const Locale('hi')));
        await tester.pumpAndSettle();
        final toggle = find.byKey(const ValueKey('settings-notifications'));
        await tester.tap(toggle);
        await tester.pumpAndSettle();
        expect(
          find.text(
            lookupAppLocalizations(const Locale('hi')).notificationSettingError,
          ),
          findsOneWidget,
        );
        expect(tester.widget<SwitchListTile>(toggle).value, isTrue);
        expect(await NotificationService.instance.isEnabled(), isTrue);
        fail = false;
        await tester.tap(toggle);
        await tester.pumpAndSettle();
        expect(tester.widget<SwitchListTile>(toggle).value, isFalse);
      } finally {
        messenger.setMockMethodCallHandler(_notificationChannel, null);
        debugDefaultTargetPlatformOverride = previousPlatform;
      }
    },
  );

  test(
    'disabling device notifications persists and blocks all scheduling',
    () async {
      final previousPlatform = debugDefaultTargetPlatformOverride;
      addTearDown(() => debugDefaultTargetPlatformOverride = previousPlatform);
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      AndroidFlutterLocalNotificationsPlugin.registerWith();
      SharedPreferences.setMockInitialValues({});
      const channel = MethodChannel(
        'dexterous.com/flutter/local_notifications',
      );
      final calls = <String>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            calls.add(call.method);
            return null;
          });
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null),
      );
      final service = NotificationService.instance;
      expect(await service.isEnabled(), !kIsWeb);
      await service.setEnabled(false);
      expect(await service.isEnabled(), isFalse);
      if (!kIsWeb) {
        final prefs = await SharedPreferences.getInstance();
        expect(
          prefs.getBool(NotificationService.enabledPreferenceKey),
          isFalse,
        );
        expect(calls, ['cancelAll']);
      }
      calls.clear();
      await service.initialize();
      await service.scheduleDailyNotifications(languageCode: 'hi');
      await service.scheduleStreakSaveReminder();
      await service.showUpdateAvailable('1.10.5');
      await service.showTestNotification();
      await service.testScheduleNotification();
      expect(calls, isEmpty);
    },
  );

  test('notifications are supported only in native mobile builds', () {
    final previousPlatform = debugDefaultTargetPlatformOverride;
    addTearDown(() => debugDefaultTargetPlatformOverride = previousPlatform);
    for (final platform in TargetPlatform.values) {
      debugDefaultTargetPlatformOverride = platform;
      expect(
        NotificationService.isSupported,
        !kIsWeb &&
            (platform == TargetPlatform.android ||
                platform == TargetPlatform.iOS),
        reason: platform.name,
      );
    }
  });

  test('unsupported platforms do not load in-app notifications', () async {
    final previousPlatform = debugDefaultTargetPlatformOverride;
    addTearDown(() => debugDefaultTargetPlatformOverride = previousPlatform);
    for (final platform in TargetPlatform.values) {
      debugDefaultTargetPlatformOverride = platform;
      if (NotificationService.isSupported) continue;
      expect(await InAppNotificationService.getNotifications(), isEmpty);
      expect(await InAppNotificationService.getUnreadNotifications(), isEmpty);
      expect(await InAppNotificationService.getUnreadCount(), 0);
    }
  });

  test(
    'unsupported platforms do not schedule or modify notifications',
    () async {
      final previousPlatform = debugDefaultTargetPlatformOverride;
      addTearDown(() => debugDefaultTargetPlatformOverride = previousPlatform);
      SharedPreferences.setMockInitialValues({
        'in_app_notification_read_ids': ['existing-notification'],
      });
      for (final platform in TargetPlatform.values) {
        debugDefaultTargetPlatformOverride = platform;
        if (NotificationService.isSupported) continue;
        await NotificationService.instance.initialize();
        await NotificationService.instance.showUpdateAvailable('1.10.5');
        await NotificationService.instance.showTestNotification();
        await NotificationService.instance.testScheduleNotification();
        await NotificationService.instance.scheduleDailyNotifications();
        await NotificationService.instance.scheduleStreakSaveReminder();
        await InAppNotificationService.markAsRead('another-notification');
        await InAppNotificationService.markAllAsRead();
        await InAppNotificationService.resetReadStatus();
      }
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getStringList('in_app_notification_read_ids'), [
        'existing-notification',
      ]);
    },
  );

  testWidgets('notification button is available only on native mobile', (
    tester,
  ) async {
    final previousPlatform = debugDefaultTargetPlatformOverride;
    SharedPreferences.setMockInitialValues({});
    try {
      for (final platform in TargetPlatform.values) {
        debugDefaultTargetPlatformOverride = platform;
        await tester.pumpWidget(
          const MaterialApp(home: Scaffold(body: NotificationButton())),
        );
        await tester.pumpAndSettle();
        expect(
          find.byIcon(Icons.notifications_rounded),
          NotificationService.isSupported ? findsOneWidget : findsNothing,
          reason: platform.name,
        );
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
      }
    } finally {
      debugDefaultTargetPlatformOverride = previousPlatform;
    }
  });

  test('latest release notifications link to supported destinations', () async {
    SharedPreferences.setMockInitialValues({
      'in_app_notification_read_ids': ['whats_new_v1106'],
    });
    final notifications = await InAppNotificationService.getNotifications();
    final byId = {
      for (final notification in notifications) notification.id: notification,
    };

    const latestIds = [
      'spot_difference_v1',
      'whats_new_v1107',
      'board_games_v2',
    ];
    expect(byId.keys, containsAll(latestIds));
    expect(byId['spot_difference_v1']!.actionRoute, 'games');
    final release = byId['whats_new_v1107']!;
    expect(release.actionRoute, 'whats_new');
    expect(release.isRead, isFalse);
    expect(release.title, contains(WhatsNewService.releaseId));
    for (final locale in AppLocalizations.supportedLocales) {
      final translations = await NotificationLocalizations.load(locale);
      expect(translations.text('inApp.whats_new_v1107.message'), isNotEmpty);
    }
    expect(byId['board_games_v2']!.actionRoute, 'games');
    const olderFeatureIds = [
      'whats_new_v1102',
      'whats_new_v1106',
      'auto_themes_v1',
      'game_sounds_v1',
      'regional_festivals_v1',
      'certificates_v1',
      'new_sets_v1',
      'themes_v2',
      'languages_v1',
    ];
    for (final id in olderFeatureIds) {
      expect(byId.keys, isNot(contains(id)), reason: '$id must be hidden');
    }
  });

  test(
    'selected locale changes notification text without changing IDs',
    () async {
      SharedPreferences.setMockInitialValues({'languageCode': 'en'});
      final english = await InAppNotificationService.getNotifications();
      final hindi = await InAppNotificationService.getNotifications(
        languageCode: 'hi',
      );
      final englishById = {for (final item in english) item.id: item};
      final hindiById = {for (final item in hindi) item.id: item};

      expect(hindiById.keys, unorderedEquals(englishById.keys));
      expect(
        hindiById['daily_quiz_v1']!.title,
        isNot(englishById['daily_quiz_v1']!.title),
      );

      await InAppNotificationService.markAsRead('daily_quiz_v1');
      final unreadHindi = await InAppNotificationService.getUnreadNotifications(
        languageCode: 'hi',
      );
      expect(
        unreadHindi.map((item) => item.id),
        isNot(contains('daily_quiz_v1')),
      );
    },
  );

  test('scheduled messages use the requested persisted locale', () async {
    SharedPreferences.setMockInitialValues({'languageCode': 'en'});
    final english = await NotificationService.instance.messageForToday(
      0,
      languageCode: 'en',
      now: DateTime(2026, 11, 14),
    );
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('languageCode', 'hi');
    final hindi = await NotificationService.instance.messageForToday(
      0,
      now: DateTime(2026, 11, 14),
    );
    expect(hindi.title, isNot(english.title));
    expect(hindi.body, isNot(english.body));

    final selected = await NotificationLocalizations.loadSelected(
      languageCode: 'hi',
    );
    expect(selected.locale, const Locale('hi'));
  });

  test('What’s New prompts once for the current release', () async {
    SharedPreferences.setMockInitialValues({});
    expect(await WhatsNewService.shouldShowRelease(), isTrue);
    await WhatsNewService.markReleaseShown();
    expect(await WhatsNewService.shouldShowRelease(), isFalse);
  });
}
