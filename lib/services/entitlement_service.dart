import 'dart:convert';

import 'package:crypto/crypto.dart';

import '../models/app_theme.dart';
import 'account_preferences.dart';

enum CouponRedeemResult { success, invalid, alreadyRedeemed, throttled }

class EntitlementService {
  EntitlementService._();

  static const _entitlementsKey = 'coupon_entitlements_v1';
  static const _redeemedKey = 'coupon_redeemed_v1';
  static const _masterSalt = '1ed43c980d9763b1cc43f84262466f86';
  static const _masterHash =
      '47baf426ca54e828e8c4b88960b43125d7a6d12cdf0cfcc2e8090dcb341ae076';

  static final Set<String> _entitlements = {};
  static final Set<String> _redeemed = {};
  static DateTime? _lastInvalidAttempt;

  static const Map<String, String> _coupons = {
    '48bca35f5124aae1e9487a61c756c119b6036b7b14c76210ab1e8730086e60c1':
        '562f34c4ff3767cb384575fc1b5d132e|all_themes',
    '68a06f5a48d7b6a234a54e759a7fa53538627ba63064b9e75b5a81d5ded00c8c':
        '1777a22ebe16eddb0419ac10cdeb7eee|all_games',
    'e55c9a2df1d8946b594947c8f1c4dd2881a602b54db11fd86a1de581d53c194e':
        'eadf55697b2b42ed916d693ef7bc6d92|all_quizzes',
    'c8492e812290decb154d101434734acdff26490d56e42ed6068982d99e3488fc':
        '4e1f054c865c03df8b8f771cd750e6a3|certificates',
    '4fb8720e697572f4d295932d1405616542f28a226e6e68d0eb4bdfdfe6a340b9':
        'c7c9f7744f6492087ff8db0e85cc3fd3|achievements',
    '4aa5eb53890c2d8d013143e870f2a41ce054dca87fbddc6d02aca546c42e6cb4':
        '2bfab485fdb90b79fe8fbb5e232bfb30|theme:barbee',
    '7e30b2e97fca15d89d5390e53726e78fb2bdfaffb029dc0670b80164ff1ce08b':
        '9c469832342f45f11485e8987f9034c0|theme:valentineDay',
    'cf0ae8dfadb5491de323f7fa922b63b40b97cb2a584fa6c041d450751769ddb9':
        'd7ec781ad0d0c4d4c0a701cdff8bbc74|theme:dqSpecial',
    '559bc7e2fc72bf5f12b60d4fead5900dc95f8bd03933d4677b91192d31e11531':
        '4e894d144afb50c5a62285f047992fda|theme:avengersDoomsday',
    '1c9cc4fa346bf1977963d8cd66f767100b3e621a534652f55daea89ec0c7ca2d':
        '8fa6049a65717bc1c92b49fbdf34a306|theme:king',
    '9da3a9ecdb820870fca665004b0605a99ddc3094fdbfe86af34c26a00527e2d2':
        'f0cb1ac4875dd0c9f97b0c22754bab8a|theme:dunePartThree',
    '3851e65d5691d8e81003cce5923bc81d8df706f69219112167f01311e3dc2847':
        '809fdff50182b72c0e0100e9ee9b40c8|theme:golmaalFive',
    '0682075c2885e90d207d37d77633169b69f466185050d6d7c3353256418f197d':
        '6d7a087e0ddd994c98038046f064e475|theme:loveAndWar',
    '16a78b00e29ab885a504a9c682fd130b7ab8f467ceb9c300c2f76b5630bad720':
        'd32f827d482f70c9f291a3ab5aaf4131|theme:prideOfBharat',
    '4f784b22d42b54c4115646fc36514474f9411f985b76ebefc4bdfac9a1edb9c9':
        '27f8b15cf70bb19777bca3beba072ab1|theme:naagzilla',
    '2cfaf785bc8856a39e15da51ef043c3c8b7c7e492cb8b0b3a21bcffc5f3afcd0':
        'd7343f21d953add52a21059f3434788f|theme:lagJaGale',
    '305bf9cbf91e98e2aedce94aa01f808ffe73eb6c0ca75f70649913cff0fa3c13':
        'f49ac77f481ee615611c59d37a7a0a08|theme:spiderManBeyondTheSpiderVerse',
    'c7b85c681384410de2cf7bd9d071db0eba47ce2e5aaeb63309e5786403abc165':
        '14fb0c8aa7a770fd5b91f9d4148784e2|theme:supermanManOfTomorrow',
    '3c80f01cde742dff9114f27f1cd80bf71429f234e6f9f17913a39ae48e889ae4':
        '957ca1ca53e063f7e3afcb786b1efcbd|theme:tumbbadTwo',
    'e8d3aabf59ddab09fd33616c587a02f8acf2963fa6e8c4a6334ee6524d922944':
        '0a146b52fd40199402b0574fdb03b63a|theme:frozenThree',
    '2d8426d2aaa7c48ba957aa05d82594314bcdc610c54b72a5abfa5f95eb8a932c':
        '8c3c8ecea5d81143a9f48fb0a82eb1d6|theme:avengersSecretWars',
    '5b85226ed85fa9985d05b583d12487bdea0e682e7022d01d033df98c9e93efeb':
        '80ea8d82aafdc869ec24528ea8a10fac|timer_extended',
    '182c914c9ba45ada5276697d81e2ed448e2fce8cea94e3f3a8575a1ea0fd67fc':
        'a8e2b933edbbd8188a54d739366ed65b|timer_off',
    'a8566980993d90791b1b4fc0b310a15036d7ccba616c9b27bb92f9853eef4534':
        '86e924f478210239f3e5c5d18355a99f|ironman_champion',
  };

  static String normalize(String code) => code.trim().toUpperCase();

  static String _hash(String normalizedCode, String salt) =>
      sha256.convert(utf8.encode(salt + normalizedCode)).toString();

  static Future<void> load() async {
    final prefs = await AccountPreferences.getInstance();
    _entitlements
      ..clear()
      ..addAll(prefs.getStringList(_entitlementsKey) ?? const []);
    _redeemed
      ..clear()
      ..addAll(prefs.getStringList(_redeemedKey) ?? const []);
  }

  static Future<CouponRedeemResult> redeem(String rawCode) async {
    final code = normalize(rawCode);
    if (code.isEmpty) return CouponRedeemResult.invalid;

    final now = DateTime.now();
    if (_lastInvalidAttempt != null &&
        now.difference(_lastInvalidAttempt!).inSeconds < 5) {
      return CouponRedeemResult.throttled;
    }

    final masterHash = _hash(code, _masterSalt);
    if (masterHash == _masterHash) {
      return _redeem('master', 'master');
    }

    for (final entry in _coupons.entries) {
      final parts = entry.value.split('|');
      if (parts.length != 2) continue;
      if (_hash(code, parts.first) != entry.key) continue;
      return _redeem(entry.key, parts[1]);
    }

    _lastInvalidAttempt = now;
    return CouponRedeemResult.invalid;
  }

  static Future<CouponRedeemResult> _redeem(
    String redeemedId,
    String entitlement,
  ) async {
    await load();
    if (_redeemed.contains(redeemedId)) {
      return CouponRedeemResult.alreadyRedeemed;
    }

    _redeemed.add(redeemedId);
    if (entitlement == 'master') {
      _entitlements
        ..add('master')
        ..add('all_themes')
        ..add('all_quizzes')
        ..add('certificates')
        ..add('achievements')
        ..add('all_games')
        ..add('timer_extended')
        ..add('timer_off')
        ..add('ironman_champion');
    } else if (entitlement == 'ironman_champion') {
      _entitlements
        ..add('ironman_champion')
        ..add('all_themes');
    } else {
      _entitlements.add(entitlement);
    }

    final prefs = await AccountPreferences.getInstance();
    await prefs.setStringList(_entitlementsKey, _entitlements.toList());
    await prefs.setStringList(_redeemedKey, _redeemed.toList());
    return CouponRedeemResult.success;
  }

  static bool get masterUnlocked => _entitlements.contains('master');
  static bool get allThemesUnlocked =>
      masterUnlocked || _entitlements.contains('all_themes');
  static bool get allQuizzesUnlocked =>
      masterUnlocked || _entitlements.contains('all_quizzes');
  static bool get allCertificatesUnlocked =>
      masterUnlocked || _entitlements.contains('certificates');
  static bool get allAchievementsUnlocked =>
      masterUnlocked || _entitlements.contains('achievements');
  static bool get allGameLevelsUnlocked =>
      masterUnlocked || _entitlements.contains('all_games');
  static bool get extendedTimerUnlocked =>
      masterUnlocked || _entitlements.contains('timer_extended');
  static bool get timerOffUnlocked =>
      masterUnlocked || _entitlements.contains('timer_off');
  static bool get ironmanChampionUnlocked =>
      masterUnlocked || _entitlements.contains('ironman_champion');
  static const String ironmanRewardCode = 'DQ-IRON-QZ6TF88VUT';

  static bool themeUnlocked(AppThemeType theme) =>
      allThemesUnlocked ||
      _entitlements.contains('theme:${theme.name}') ||
      masterUnlocked;

  static bool quizUnlocked(String category) =>
      allQuizzesUnlocked || masterUnlocked;
  static bool certificateUnlocked(String category) =>
      allCertificatesUnlocked || masterUnlocked;
  static bool achievementUnlocked(String id) =>
      allAchievementsUnlocked || masterUnlocked;
  static bool gameLevelUnlocked(String game, int level) =>
      allGameLevelsUnlocked || masterUnlocked;
}
