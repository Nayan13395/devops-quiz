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

    // Multi-word names transliterate each word accurately.
    expect(
      UserProfileService.localizeName('Nayan Chaudhari', const Locale('mr')),
      'नयन चौधरी',
    );
    expect(
      UserProfileService.localizeName('Nayan Chaudhari', const Locale('hi')),
      'नयन चौधरी',
    );
    expect(NameLocalizer.localize('choudhari', const Locale('mr')), 'चौधरी');
    expect(NameLocalizer.localize('Shinde', const Locale('mr')), 'शिंदे');
    expect(NameLocalizer.localize('Joshi', const Locale('mr')), 'जोशी');
    expect(NameLocalizer.localize('Kulkarni', const Locale('mr')), 'कुल्कर्नी');
    expect(NameLocalizer.localize('Sharma', const Locale('hi')), 'शर्मा');
    expect(NameLocalizer.localize('Gupta', const Locale('hi')), 'गुप्ता');
    expect(NameLocalizer.localize('Deepak', const Locale('hi')), 'दीपक');
    expect(NameLocalizer.localize('Ankit', const Locale('hi')), 'अंकित');
    expect(NameLocalizer.localize('Priya', const Locale('hi')), 'प्रिया');
    expect(NameLocalizer.localize('Lakshmi', const Locale('hi')), 'लक्ष्मी');
  });

  test('100 common names transliterate cleanly across non-Latin scripts', () {
    const commonNames = <String>[
      'Nayan', 'Chaudhari', 'Aarav', 'Vivaan', 'Aditya', 'Vihaan', 'Arjun',
      'Sai', 'Reyansh', 'Ayaan', 'Krishna', 'Ishaan', 'Shaurya', 'Atharva',
      'Ananya', 'Diya', 'Myra', 'Sara', 'Aadhya', 'Pari', 'Navya', 'Kavya',
      'Riya', 'Prachi', 'Sneha', 'Pooja', 'Neha', 'Priya', 'Anjali', 'Swati',
      'Rohit', 'Virat', 'Sachin', 'Rahul', 'Amit', 'Sumit', 'Ankit', 'Nikhil',
      'Akash', 'Vikas', 'Suresh', 'Ramesh', 'Rajesh', 'Mahesh', 'Ganesh',
      'Dinesh', 'Prakash', 'Deepak', 'Manish', 'Pankaj', 'Vishal', 'Gaurav',
      'Saurabh', 'Varun', 'Tarun', 'Karan', 'Tushar', 'Pranav', 'Omkar',
      'Siddharth', 'Abhishek', 'Harsh', 'Yash', 'Dev', 'Shiva', 'Ram',
      'Lakshman', 'Bharat', 'Sharma', 'Verma', 'Gupta', 'Singh', 'Kumar',
      'Patel', 'Shah', 'Mehta', 'Joshi', 'Kulkarni', 'Deshmukh', 'Patil',
      'Shinde', 'Jadhav', 'Chavan', 'Sawant', 'Pawar', 'Kadam', 'More',
      'Kale', 'Tiwari', 'Mishra', 'Pandey', 'Dubey', 'Yadav', 'Reddy',
      'Nair', 'Menon', 'Pillai', 'Ansari', 'Ali', 'Emily',
    ];
    expect(commonNames.length, 100);

    const nonLatinLocales = [
      Locale('mr'), Locale('hi'), Locale('bn'), Locale('as'),
      Locale('gu'), Locale('pa'), Locale('or'), Locale('ta'),
      Locale('te'), Locale('kn'), Locale('ml'), Locale('ru'),
      Locale('ja'), Locale('ar'), Locale('ur'), Locale('mni'),
      Locale('sat'),
    ];

    for (final locale in nonLatinLocales) {
      for (final name in commonNames) {
        final out = NameLocalizer.localize(name, locale);
        expect(out, isNotEmpty, reason: '$locale: $name');
        expect(
          RegExp(r'[A-Za-z]').hasMatch(out),
          isFalse,
          reason: '$locale left ASCII in $name -> $out',
        );
      }
    }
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
