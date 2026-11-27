import 'dart:convert';

import 'package:devops_quiz/app_localization_delegates.dart';
import 'package:devops_quiz/l10n/app_localizations.dart';
import 'package:devops_quiz/l10n/notification_localizations.dart';
import 'package:devops_quiz/screens/notification_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _technicalTerms = [
  'DevOps Quiz',
  'DevOps',
  'Google Play',
  'Docker',
  'Kubernetes',
  'Linux',
  'Terraform',
  'Bash',
  'Python',
  'Perl',
  'PowerShell',
  'JavaScript',
  'Ruby',
  'Infrastructure as Code',
  'IaC',
];

Widget _app(Locale locale) => MaterialApp(
  locale: locale,
  localizationsDelegates: appLocalizationDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: const NotificationScreen(),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('notification translations preserve technical product names', () async {
    Map<String, String> strings(Object? value, [String path = '']) {
      if (value is String) return {path: value};
      if (value is Map<String, dynamic>) {
        return {
          for (final entry in value.entries)
            ...strings(entry.value, '$path.${entry.key}'),
        };
      }
      if (value is List) {
        return {
          for (final (index, item) in value.indexed)
            ...strings(item, '$path[$index]'),
        };
      }
      return {};
    }

    final source = strings(
      jsonDecode(await rootBundle.loadString('assets/notifications/en.json')),
    );
    for (final locale in AppLocalizations.supportedLocales) {
      final translated = strings(
        jsonDecode(
          await rootBundle.loadString(
            'assets/notifications/${locale.languageCode}.json',
          ),
        ),
      );
      expect(translated.keys.toSet(), source.keys.toSet());
      for (final entry in source.entries) {
        for (final term in _technicalTerms.where(entry.value.contains)) {
          expect(
            translated[entry.key],
            contains(term),
            reason: '${locale.languageCode}: ${entry.key} must retain $term',
          );
        }
      }
    }
  });

  test(
    'reviewed native-script technical phrases avoid translation artifacts',
    () async {
      const latinScriptLocales = {
        'en',
        'de',
        'es',
        'fr',
        'id',
        'it',
        'pt',
        'tr',
      };
      const pendingNativeReview = {'mni', 'sat'};
      for (final locale in AppLocalizations.supportedLocales) {
        if (latinScriptLocales.contains(locale.languageCode) ||
            pendingNativeReview.contains(locale.languageCode)) {
          continue;
        }
        final l10n = await NotificationLocalizations.load(locale);
        expect(l10n.locale.languageCode, locale.languageCode);
        final daily = l10n.dailyMessages;
        final phrases = {
          'container': daily[8].body,
          'infrastructureAsCode': daily[10].body,
          'cloudTitle': daily[11].title,
          'cloudBody': daily[11].body,
          'cloudQuizTitle': daily[19].title,
          'scriptingTitle': l10n.text('inApp.scripting_category_v1.title'),
          'scriptingBody': l10n.text('inApp.scripting_category_v1.message'),
        };
        for (final phrase in phrases.entries) {
          final localizedText = _technicalTerms.fold(
            phrase.value,
            (text, term) => text.replaceAll(term, ''),
          );
          expect(localizedText.trim(), isNotEmpty);
          expect(
            RegExp(r'[A-Za-z|]').hasMatch(localizedText),
            isFalse,
            reason:
                '${locale.languageCode}: untranslated fragment in ${phrase.key}',
          );
        }
      }
    },
  );

  test('update notification fields resolve in every supported locale', () async {
    const latinScriptLocales = {'en', 'de', 'es', 'fr', 'id', 'it', 'pt', 'tr'};
    for (final locale in AppLocalizations.supportedLocales) {
      final l10n = await NotificationLocalizations.load(locale);
      expect(l10n.locale.languageCode, locale.languageCode);
      final title = l10n
          .text('system.updateTitle')
          .replaceFirst('\u{1F680}', '')
          .trim();
      expect(
        l10n.text('inApp.appUpdate.title').toLowerCase(),
        startsWith(title.toLowerCase()),
        reason: '${locale.languageCode}: update titles must agree',
      );
      for (final path in [
        'system.updateTitle',
        'system.updateBody',
        'inApp.appUpdate.title',
        'inApp.appUpdate.message',
        'inApp.appUpdate.action',
      ]) {
        final template = l10n.text(path);
        final resolved = l10n.text(path, {'version': '1.12.0'});
        final hasVersion =
            path == 'system.updateBody' || path == 'inApp.appUpdate.title';
        expect(
          template.trim(),
          isNotEmpty,
          reason: '${locale.languageCode}: $path',
        );
        expect(
          RegExp(r'\{version\}').allMatches(template).length,
          hasVersion ? 1 : 0,
        );
        if (hasVersion) expect(resolved, contains('1.12.0'));
        expect(
          resolved,
          isNot(contains('{')),
          reason: '${locale.languageCode}: $path',
        );
        if (path == 'system.updateBody' || path == 'inApp.appUpdate.message') {
          expect(template, contains('DevOps Quiz'));
          expect(template, contains('Google Play'));
        }
        if (!latinScriptLocales.contains(locale.languageCode) &&
            locale.languageCode != 'hi' &&
            locale.languageCode != 'mr') {
          final localizedText = template
              .replaceAll('DevOps Quiz', '')
              .replaceAll('Google Play', '')
              .replaceAll('v{version}', '')
              .replaceAll('{version}', '');
          expect(
            RegExp(r'[A-Za-z|]').hasMatch(localizedText),
            isFalse,
            reason:
                '${locale.languageCode}: stray English or broken separator in $path',
          );
        }
      }
    }
  });

  test('update titles use the requested Hindi and Marathi wording', () async {
    for (final (code, title) in [
      ('hi', 'नया अपडेट उपलब्ध है'),
      ('mr', 'नवीन अपडेट उपलब्ध आहे'),
    ]) {
      final l10n = await NotificationLocalizations.load(Locale(code));
      expect(l10n.text('system.updateTitle'), '\u{1F680} $title');
      expect(
        l10n.text('inApp.appUpdate.title', {'version': '1.12.0'}),
        '$title: v1.12.0 \u{1F680}',
      );
    }
  });

  testWidgets('notification screen follows locale changes', (tester) async {
    final now = DateTime.now();
    SharedPreferences.setMockInitialValues({
      'languageCode': 'en',
      'daily_login_bonus_last_date':
          '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}',
    });

    await tester.pumpWidget(_app(const Locale('en')));
    await tester.pumpAndSettle();
    expect(find.text('Notifications'), findsOneWidget);

    final hindi = await NotificationLocalizations.load(const Locale('hi'));
    await tester.pumpWidget(_app(const Locale('hi')));
    await tester.pumpAndSettle();
    expect(find.text(hindi.text('screen.title')), findsOneWidget);
    expect(find.text(hindi.text('screen.readAll')), findsOneWidget);
    expect(find.text('Notifications'), findsNothing);
  });
}
