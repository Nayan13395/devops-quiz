import 'package:tithi_engine/data/india.dart';
import 'package:tithi_engine/tithi_engine.dart';

import 'national_day_service.dart';

enum FestivalKind {
  diwali,
  makarSankranti,
  holi,
  ganapati,
  gudiPadwa,
  navratri,
  christmas,
  halloween,
  peace,
  sports,
  animals,
  nationalDay,
}

class FestivalWindow {
  const FestivalWindow({
    required this.kind,
    required this.startsOn,
    required this.endsOn,
    this.countryCode,
    this.label,
  });

  final FestivalKind kind;
  final DateTime startsOn;
  final DateTime endsOn;
  final String? countryCode;
  final String? label;

  bool contains(DateTime indianDate) {
    final date = DateTime.utc(
      indianDate.year,
      indianDate.month,
      indianDate.day,
    );
    return !date.isBefore(startsOn) && !date.isAfter(endsOn);
  }
}

class FestivalCalendarService {
  FestivalCalendarService._();

  static const Duration _indiaOffset = Duration(hours: 5, minutes: 30);
  static final Panchang _panchang = Panchang([registerIndia]);
  static final Map<int, List<FestivalWindow>> _yearCache = {};
  static const Set<String> _diwaliCountries = {
    'IN',
    'NP',
    'LK',
    'BD',
    'MY',
    'SG',
    'MU',
  };
  static const Set<String> _holiCountries = {'IN', 'NP', 'BD'};
  static const Set<String> _ganapatiCountries = {'IN'};
  static const Set<String> _navratriCountries = {'IN', 'NP'};
  static const Set<String> _halloweenCountries = {
    'US',
    'CA',
    'GB',
    'IE',
    'AU',
    'NZ',
    'FR',
    'DE',
    'ES',
    'IT',
    'NL',
    'BE',
    'AT',
    'CH',
    'PL',
    'PT',
    'DK',
    'SE',
    'NO',
    'FI',
  };

  static FestivalWindow? activeNow([DateTime? instant]) {
    final indiaNow = (instant ?? DateTime.now()).toUtc().add(_indiaOffset);
    return activeOn(indiaNow);
  }

  static FestivalWindow? activeOn(DateTime indianDate) {
    final date = DateTime.utc(
      indianDate.year,
      indianDate.month,
      indianDate.day,
    );

    for (final year in [date.year - 1, date.year, date.year + 1]) {
      for (final window in windowsForYear(year)) {
        if (window.contains(date)) return window;
      }
    }

    return null;
  }

  static List<FestivalWindow> activeWindowsNow({
    DateTime? instant,
    String? countryCode,
  }) => activeWindowsOn(
    (instant ?? DateTime.now()).toLocal(),
    countryCode: countryCode,
  );

  static List<FestivalWindow> activeWindowsOn(
    DateTime date, {
    String? countryCode,
  }) {
    final selectedCountry = countryCode?.toUpperCase();
    final windows = <FestivalWindow>[
      for (final year in [date.year - 1, date.year, date.year + 1])
        ...windowsForYear(year).where(
          (window) =>
              window.contains(date) &&
              _isAvailableInCountry(window, selectedCountry),
        ),
    ];
    if (selectedCountry != null) {
      for (final country in NationalDayService.countries.where(
        (country) => country.code == selectedCountry,
      )) {
        for (final day in country.days) {
          if (day.month != date.month ||
              day.day != date.day ||
              (day.year != null && day.year != date.year)) {
            continue;
          }
          windows.add(
            FestivalWindow(
              kind: FestivalKind.nationalDay,
              startsOn: DateTime.utc(date.year, day.month, day.day),
              endsOn: DateTime.utc(date.year, day.month, day.day),
              countryCode: country.code,
              label: '${country.name}: ${day.name}',
            ),
          );
        }
      }
    }
    return List.unmodifiable(windows);
  }

  static String? launcherIconOn(DateTime date, {String? countryCode}) {
    if (DateTime.utc(date.year, date.month, date.day)
        .isBefore(DateTime.utc(2026, 11, 27))) return null;
    if ((date.month == 12 && date.day == 31) ||
        (date.month == 1 && date.day == 1)) return 'countdown';
    for (final window in windowsForYear(date.year)) {
      if (!window.contains(date)) continue;
      if (window.kind == FestivalKind.diwali) return 'diwali_lamps';
      if (window.kind == FestivalKind.makarSankranti) return 'sankranti';
      if (window.kind == FestivalKind.christmas) return 'christmas';
    }
    final active = activeWindowsOn(date, countryCode: countryCode).toList()
      ..sort((first, second) => first.endsOn.difference(first.startsOn)
          .compareTo(second.endsOn.difference(second.startsOn)));
    for (final window in active) {
      final icon = switch (window.kind) {
        FestivalKind.holi => 'holi',
        FestivalKind.ganapati => 'ganapati',
        FestivalKind.gudiPadwa => 'gudi_padwa',
        FestivalKind.navratri => 'navratri',
        FestivalKind.halloween => 'pumpkins',
        FestivalKind.nationalDay => 'national',
        _ => switch (window.label) {
          'Gandhi Jayanti' => 'gandhi',
          'International Day of Sport' => 'sport',
          'World Football Day' => 'football',
          'World Basketball Day' => 'basketball',
          'World Animal Day' => 'animals',
          'World Wildlife Day' => 'wildlife',
          _ => null,
        },
      };
      if (icon != null) return icon;
    }
    return null;
  }

  static bool _isAvailableInCountry(
    FestivalWindow window,
    String? countryCode,
  ) {
    if (countryCode == null) return true;
    return switch (window.kind) {
      FestivalKind.diwali => _diwaliCountries.contains(countryCode),
      FestivalKind.holi => _holiCountries.contains(countryCode),
      FestivalKind.ganapati => _ganapatiCountries.contains(countryCode),
      FestivalKind.gudiPadwa => countryCode == 'IN',
      FestivalKind.navratri => _navratriCountries.contains(countryCode),
      FestivalKind.makarSankranti => countryCode == 'IN' || countryCode == 'NP',
      FestivalKind.halloween => _halloweenCountries.contains(countryCode),
      FestivalKind.peace =>
        window.label != 'Gandhi Jayanti' || countryCode == 'IN',
      _ => true,
    };
  }

  static List<FestivalWindow> windowsForYear(int year) {
    return _yearCache.putIfAbsent(year, () {
      final windows = <FestivalWindow>[];

      void addTithiFestival(
        LunarMonth month,
        Tithi tithi,
        FestivalKind kind, {
        int daysBefore = 0,
        int daysAfter = 0,
        String? label,
      }) {
        final date = _panchang.findDate(month, tithi, year, City.ujjain);
        if (date == null) return;

        final observance = DateTime.utc(date.year, date.month, date.day);
        windows.add(
          FestivalWindow(
            kind: kind,
            startsOn: observance.subtract(Duration(days: daysBefore)),
            endsOn: observance.add(Duration(days: daysAfter)),
            label: label,
          ),
        );
      }

      addTithiFestival(
        LunarMonth.chaitra,
        Tithi.shukla(1),
        FestivalKind.gudiPadwa,
        label: 'Gudi Padwa',
      );
      addTithiFestival(
        LunarMonth.kartika,
        Tithi.krishna(15),
        FestivalKind.diwali,
        daysBefore: 2,
        daysAfter: 2,
      );
      addTithiFestival(
        LunarMonth.phalguna,
        Tithi.shukla(15),
        FestivalKind.holi,
      );
      addTithiFestival(
        LunarMonth.bhadrapada,
        Tithi.shukla(4),
        FestivalKind.ganapati,
        daysAfter: 9,
      );
      addTithiFestival(
        LunarMonth.ashvina,
        Tithi.shukla(1),
        FestivalKind.navratri,
        daysAfter: 8,
      );
      addTithiFestival(
        LunarMonth.vaishakha,
        Tithi.shukla(15),
        FestivalKind.peace,
        label: 'Buddha Purnima',
      );
      for (final (month, day, kind, label) in [
        (10, 31, FestivalKind.halloween, 'Halloween'),
        (10, 2, FestivalKind.peace, 'Gandhi Jayanti'),
        (9, 21, FestivalKind.peace, 'International Day of Peace'),
        (4, 6, FestivalKind.sports, 'International Day of Sport'),
        (5, 25, FestivalKind.sports, 'World Football Day'),
        (12, 21, FestivalKind.sports, 'World Basketball Day'),
        (10, 4, FestivalKind.animals, 'World Animal Day'),
        (3, 3, FestivalKind.animals, 'World Wildlife Day'),
      ]) {
        final date = DateTime.utc(year, month, day);
        windows.add(
          FestivalWindow(
            kind: kind,
            startsOn: date,
            endsOn: date,
            label: label,
          ),
        );
      }

      windows.add(
        FestivalWindow(
          kind: FestivalKind.makarSankranti,
          startsOn: DateTime.utc(year, 1, 14),
          endsOn: DateTime.utc(year, 1, 15),
        ),
      );
      windows.add(
        FestivalWindow(
          kind: FestivalKind.christmas,
          startsOn: DateTime.utc(year, 12, 24),
          endsOn: DateTime.utc(year, 12, 26),
        ),
      );

      windows.sort(
        (first, second) => first.startsOn.compareTo(second.startsOn),
      );
      return List.unmodifiable(windows);
    });
  }
}
