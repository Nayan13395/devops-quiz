import 'package:devops_quiz/l10n/app_localizations.dart';
import 'package:devops_quiz/services/name_localizer.dart';
import 'package:devops_quiz/services/user_profile_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('NameLocalizer transliterates Latin usernames into target scripts', () {
    expect(NameLocalizer.localize('Nayan', const Locale('en')), 'Nayan');
    expect(NameLocalizer.localize('Nayan', const Locale('mr')), 'नयन');
    expect(NameLocalizer.localize('Nayan', const Locale('hi')), 'नयन');
    expect(NameLocalizer.localize('Nayan', const Locale('bn')), 'নয়ন');
    expect(NameLocalizer.localize('Nayan', const Locale('gu')), 'નયન');
    expect(NameLocalizer.localize('Nayan', const Locale('pa')), 'ਨਯਨ');
    expect(NameLocalizer.localize('Nayan', const Locale('ta')), 'நயன்');
    expect(NameLocalizer.localize('Nayan', const Locale('te')), 'నయన్');
    expect(NameLocalizer.localize('Nayan', const Locale('kn')), 'ನಯನ್');
    expect(NameLocalizer.localize('Nayan', const Locale('ml')), 'നയൻ');
    expect(NameLocalizer.localize('Nayan', const Locale('ru')), 'Наян');
    expect(NameLocalizer.localize('Nayan', const Locale('ja')), 'ナヤン');
    expect(NameLocalizer.localize('Nayan', const Locale('ar')), 'نايان');

    // Already non-Latin names are preserved untouched.
    expect(NameLocalizer.localize('नयन', const Locale('mr')), 'नयन');
    expect(NameLocalizer.localize('नयन', const Locale('en')), 'नयन');

    // Multi-word names transliterate each word.
    expect(
      UserProfileService.localizeName('Nayan Chaudhari', const Locale('mr')),
      isNot('Nayan Chaudhari'),
    );
  });

  test('hiUser greeting combines localized greeting and localized username', () {
    final mr = lookupAppLocalizations(const Locale('mr'));
    final hi = lookupAppLocalizations(const Locale('hi'));
    expect(
      mr.hiUser(UserProfileService.localizeName('Nayan', const Locale('mr'))),
      'नमस्कार नयन',
    );
    expect(
      hi.hiUser(UserProfileService.localizeName('Nayan', const Locale('hi'))),
      'नमस्ते नयन',
    );
  });
}
