import 'dart:ui';

/// Phonetic transliteration of Latin usernames into the active app locale's
/// script so greetings like "Hi Nayan" match the selected language.
///
/// Names that already contain non-ASCII letters or use Latin-script locales
/// are returned unchanged.
class NameLocalizer {
  NameLocalizer._();

  static const Set<String> _indicDevanagari = {
    'hi',
    'mr',
    'ne',
    'sa',
    'mai',
    'doi',
    'gom',
  };

  static const Set<String> _latinLocales = {
    'en',
    'es',
    'fr',
    'de',
    'it',
    'pt',
    'id',
    'tr',
    'zh',
  };

  static String localize(String name, Locale locale) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return trimmed;

    final lang = locale.languageCode.toLowerCase();
    if (_latinLocales.contains(lang)) return trimmed;

    // Only transliterate words made of basic Latin letters; keep already
    // localized scripts, numbers, or symbols untouched.
    if (!RegExp(r'[A-Za-z]').hasMatch(trimmed) ||
        RegExp(r'[^\x00-\x7F]').hasMatch(trimmed)) {
      return trimmed;
    }

    final words = trimmed.split(RegExp(r'\s+'));
    return words.map((w) => _transliterateWord(w, lang)).join(' ');
  }

  static String _transliterateWord(String word, String lang) {
    if (!RegExp(r'^[A-Za-z]+$').hasMatch(word)) return word;
    final lower = word.toLowerCase();

    if (_indicDevanagari.contains(lang)) {
      return _toIndic(lower, _devanagari);
    }
    if (lang == 'bn' || lang == 'as') {
      return _toIndic(lower, _bengali, isAssamese: lang == 'as');
    }
    if (lang == 'gu') return _toIndic(lower, _gujarati);
    if (lang == 'pa') return _toIndic(lower, _gurmukhi);
    if (lang == 'or') return _toIndic(lower, _odia);
    if (lang == 'ta') {
      return _toIndic(lower, _tamil, dropInherentFinalA: true, isTamil: true);
    }
    if (lang == 'te') return _toIndic(lower, _telugu, dropInherentFinalA: true);
    if (lang == 'kn') return _toIndic(lower, _kannada, dropInherentFinalA: true);
    if (lang == 'ml') {
      return _toIndic(
        lower,
        _malayalam,
        dropInherentFinalA: true,
        isMalayalam: true,
      );
    }
    if (lang == 'ru') return _toCyrillic(lower);
    if (lang == 'ar' || lang == 'ur' || lang == 'sd') return _toArabic(lower);
    if (lang == 'ja') return _toKatakana(lower);
    if (lang == 'mni') return _toMeitei(lower);
    if (lang == 'sat') return _toOlChiki(lower);
    return word;
  }

  static const _indicConsonants = <String, String>{
    'kh': 'kh',
    'gh': 'gh',
    'ch': 'ch',
    'jh': 'jh',
    'th': 'th',
    'dh': 'dh',
    'ph': 'ph',
    'bh': 'bh',
    'sh': 'sh',
    'k': 'k',
    'g': 'g',
    'c': 'k',
    'j': 'j',
    't': 't',
    'd': 'd',
    'n': 'n',
    'p': 'p',
    'f': 'ph',
    'b': 'b',
    'm': 'm',
    'y': 'y',
    'r': 'r',
    'l': 'l',
    'v': 'v',
    'w': 'v',
    's': 's',
    'h': 'h',
    'z': 'j',
    'q': 'k',
    'x': 'ks',
  };

  static const _devanagari = _IndicScript(
    vowels: {'a': 'अ', 'aa': 'आ', 'i': 'इ', 'ee': 'ई', 'u': 'उ', 'oo': 'ऊ', 'e': 'ए', 'ai': 'ऐ', 'o': 'ओ', 'au': 'औ'},
    matras: {'a': '', 'aa': 'ा', 'i': 'ि', 'ee': 'ी', 'u': 'ु', 'oo': 'ू', 'e': 'े', 'ai': 'ै', 'o': 'ो', 'au': 'ौ'},
    consonants: {
      'k': 'क', 'kh': 'ख', 'g': 'ग', 'gh': 'घ', 'ch': 'च', 'jh': 'झ',
      'j': 'ज', 't': 'त', 'th': 'थ', 'd': 'द', 'dh': 'ध', 'n': 'न',
      'p': 'प', 'ph': 'फ', 'b': 'ब', 'bh': 'भ', 'm': 'म', 'y': 'य',
      'r': 'र', 'l': 'ल', 'v': 'व', 'sh': 'श', 's': 'स', 'h': 'ह', 'ks': 'क्ष',
    },
    virama: '्',
  );

  static const _bengali = _IndicScript(
    vowels: {'a': 'অ', 'aa': 'আ', 'i': 'ই', 'ee': 'ঈ', 'u': 'উ', 'oo': 'ঊ', 'e': 'এ', 'ai': 'ঐ', 'o': 'ও', 'au': 'ঔ'},
    matras: {'a': '', 'aa': 'া', 'i': 'ি', 'ee': 'ী', 'u': 'ু', 'oo': 'ূ', 'e': 'ে', 'ai': 'ৈ', 'o': 'ো', 'au': 'ৌ'},
    consonants: {
      'k': 'ক', 'kh': 'খ', 'g': 'গ', 'gh': 'ঘ', 'ch': 'চ', 'jh': 'ঝ',
      'j': 'জ', 't': 'ত', 'th': 'থ', 'd': 'দ', 'dh': 'ধ', 'n': 'ন',
      'p': 'প', 'ph': 'ফ', 'b': 'ব', 'bh': 'ভ', 'm': 'ম', 'y': 'য়',
      'r': 'র', 'l': 'ল', 'v': 'ভ', 'sh': 'শ', 's': 'স', 'h': 'হ', 'ks': 'ক্ষ',
    },
    virama: '্',
  );

  static const _gujarati = _IndicScript(
    vowels: {'a': 'અ', 'aa': 'આ', 'i': 'ઇ', 'ee': 'ઈ', 'u': 'ઉ', 'oo': 'ઊ', 'e': 'એ', 'ai': 'ઐ', 'o': 'ઓ', 'au': 'ઔ'},
    matras: {'a': '', 'aa': 'ા', 'i': 'િ', 'ee': 'ી', 'u': 'ુ', 'oo': 'ૂ', 'e': 'ે', 'ai': 'ૈ', 'o': 'ો', 'au': 'ૌ'},
    consonants: {
      'k': 'ક', 'kh': 'ખ', 'g': 'ગ', 'gh': 'ઘ', 'ch': 'ચ', 'jh': 'ઝ',
      'j': 'જ', 't': 'ત', 'th': 'થ', 'd': 'દ', 'dh': 'ધ', 'n': 'ન',
      'p': 'પ', 'ph': 'ફ', 'b': 'બ', 'bh': 'ભ', 'm': 'મ', 'y': 'ય',
      'r': 'ર', 'l': 'લ', 'v': 'વ', 'sh': 'શ', 's': 'સ', 'h': 'હ', 'ks': 'ક્ષ',
    },
    virama: '્',
  );

  static const _gurmukhi = _IndicScript(
    vowels: {'a': 'ਅ', 'aa': 'ਆ', 'i': 'ਇ', 'ee': 'ਈ', 'u': 'ਉ', 'oo': 'ਊ', 'e': 'ਏ', 'ai': 'ਐ', 'o': 'ਓ', 'au': 'ਔ'},
    matras: {'a': '', 'aa': 'ਾ', 'i': 'ਿ', 'ee': 'ੀ', 'u': 'ੁ', 'oo': 'ੂ', 'e': 'ੇ', 'ai': 'ੈ', 'o': 'ੋ', 'au': 'ੌ'},
    consonants: {
      'k': 'ਕ', 'kh': 'ਖ', 'g': 'ਗ', 'gh': 'ਘ', 'ch': 'ਚ', 'jh': 'ਝ',
      'j': 'ਜ', 't': 'ਤ', 'th': 'ਥ', 'd': 'ਦ', 'dh': 'ਧ', 'n': 'ਨ',
      'p': 'ਪ', 'ph': 'ਫ', 'b': 'ਬ', 'bh': 'ਭ', 'm': 'ਮ', 'y': 'ਯ',
      'r': 'ਰ', 'l': 'ਲ', 'v': 'ਵ', 'sh': 'ਸ਼', 's': 'ਸ', 'h': 'ਹ', 'ks': 'ਕਸ਼',
    },
    virama: '੍',
  );

  static const _odia = _IndicScript(
    vowels: {'a': 'ଅ', 'aa': 'ଆ', 'i': 'ଇ', 'ee': 'ଈ', 'u': 'ଉ', 'oo': 'ଊ', 'e': 'ଏ', 'ai': 'ଐ', 'o': 'ଓ', 'au': 'ଔ'},
    matras: {'a': '', 'aa': 'ା', 'i': 'ି', 'ee': 'ୀ', 'u': 'ୁ', 'oo': 'ୂ', 'e': 'େ', 'ai': 'ୈ', 'o': 'ୋ', 'au': 'ୌ'},
    consonants: {
      'k': 'କ', 'kh': 'ଖ', 'g': 'ଗ', 'gh': 'ଘ', 'ch': 'ଚ', 'jh': 'ଝ',
      'j': 'ଜ', 't': 'ତ', 'th': 'ଥ', 'd': 'ଦ', 'dh': 'ଧ', 'n': 'ନ',
      'p': 'ପ', 'ph': 'ଫ', 'b': 'ବ', 'bh': 'ଭ', 'm': 'ମ', 'y': 'ୟ',
      'r': 'ର', 'l': 'ଲ', 'v': 'ଭ', 'sh': 'ଶ', 's': 'ସ', 'h': 'ହ', 'ks': 'କ୍ଷ',
    },
    virama: '୍',
  );

  static const _tamil = _IndicScript(
    vowels: {'a': 'அ', 'aa': 'ஆ', 'i': 'இ', 'ee': 'ஈ', 'u': 'உ', 'oo': 'ஊ', 'e': 'ஏ', 'ai': 'ஐ', 'o': 'ஓ', 'au': 'ஔ'},
    matras: {'a': '', 'aa': 'ா', 'i': 'ி', 'ee': 'ீ', 'u': 'ு', 'oo': 'ூ', 'e': 'ே', 'ai': 'ை', 'o': 'ோ', 'au': 'ௌ'},
    consonants: {
      'k': 'க', 'kh': 'க', 'g': 'க', 'gh': 'க', 'ch': 'ச', 'jh': 'ஜ',
      'j': 'ஜ', 't': 'த', 'th': 'த', 'd': 'த', 'dh': 'த', 'n': 'ந',
      'p': 'ப', 'ph': 'ப', 'b': 'ப', 'bh': 'ப', 'm': 'ம', 'y': 'ய',
      'r': 'ர', 'l': 'ல', 'v': 'வ', 'sh': 'ஷ', 's': 'ஸ', 'h': 'ஹ', 'ks': 'க்ஷ',
    },
    virama: '்',
  );

  static const _telugu = _IndicScript(
    vowels: {'a': 'అ', 'aa': 'ఆ', 'i': 'ఇ', 'ee': 'ఈ', 'u': 'ఉ', 'oo': 'ఊ', 'e': 'ఏ', 'ai': 'ఐ', 'o': 'ఓ', 'au': 'ఔ'},
    matras: {'a': '', 'aa': 'ా', 'i': 'ి', 'ee': 'ీ', 'u': 'ు', 'oo': 'ూ', 'e': 'ే', 'ai': 'ై', 'o': 'ో', 'au': 'ౌ'},
    consonants: {
      'k': 'క', 'kh': 'ఖ', 'g': 'గ', 'gh': 'ఘ', 'ch': 'చ', 'jh': 'ఝ',
      'j': 'జ', 't': 'త', 'th': 'థ', 'd': 'ద', 'dh': 'ధ', 'n': 'న',
      'p': 'ప', 'ph': 'ఫ', 'b': 'బ', 'bh': 'భ', 'm': 'మ', 'y': 'య',
      'r': 'ర', 'l': 'ల', 'v': 'వ', 'sh': 'శ', 's': 'స', 'h': 'హ', 'ks': 'క్ష',
    },
    virama: '్',
  );

  static const _kannada = _IndicScript(
    vowels: {'a': 'ಅ', 'aa': 'ಆ', 'i': 'ಇ', 'ee': 'ಈ', 'u': 'ಉ', 'oo': 'ಊ', 'e': 'ಏ', 'ai': 'ಐ', 'o': 'ಓ', 'au': 'ಔ'},
    matras: {'a': '', 'aa': 'ಾ', 'i': 'ಿ', 'ee': 'ೀ', 'u': 'ು', 'oo': 'ೂ', 'e': 'ೇ', 'ai': 'ೈ', 'o': 'ೋ', 'au': 'ೌ'},
    consonants: {
      'k': 'ಕ', 'kh': 'ಖ', 'g': 'ಗ', 'gh': 'ಘ', 'ch': 'ಚ', 'jh': 'ಝ',
      'j': 'ಜ', 't': 'ತ', 'th': 'ಥ', 'd': 'ದ', 'dh': 'ಧ', 'n': 'ನ',
      'p': 'ಪ', 'ph': 'ಫ', 'b': 'ಬ', 'bh': 'ಭ', 'm': 'ಮ', 'y': 'ಯ',
      'r': 'ರ', 'l': 'ಲ', 'v': 'ವ', 'sh': 'ಶ', 's': 'ಸ', 'h': 'ಹ', 'ks': 'ಕ್ಷ',
    },
    virama: '್',
  );

  static const _malayalam = _IndicScript(
    vowels: {'a': 'അ', 'aa': 'ആ', 'i': 'ഇ', 'ee': 'ഈ', 'u': 'ഉ', 'oo': 'ഊ', 'e': 'ഏ', 'ai': 'ഐ', 'o': 'ഓ', 'au': 'ഔ'},
    matras: {'a': '', 'aa': 'ാ', 'i': 'ി', 'ee': 'ീ', 'u': 'ു', 'oo': 'ൂ', 'e': 'േ', 'ai': 'ൈ', 'o': 'ോ', 'au': 'ൗ'},
    consonants: {
      'k': 'ക', 'kh': 'ഖ', 'g': 'ഗ', 'gh': 'ഘ', 'ch': 'ച', 'jh': 'ഝ',
      'j': 'ജ', 't': 'ത', 'th': 'ഥ', 'd': 'ദ', 'dh': 'ധ', 'n': 'ന',
      'p': 'പ', 'ph': 'ഫ', 'b': 'ബ', 'bh': 'ഭ', 'm': 'മ', 'y': 'യ',
      'r': 'ര', 'l': 'ല', 'v': 'വ', 'sh': 'ശ', 's': 'സ', 'h': 'ഹ', 'ks': 'ക്ഷ',
    },
    virama: '്',
  );

  static String? _matchVowel(String s, int i) {
    for (final v in const ['aa', 'ee', 'oo', 'ai', 'au']) {
      if (s.startsWith(v, i)) return v;
    }
    final ch = s[i];
    if (ch == 'a' || ch == 'i' || ch == 'u' || ch == 'e' || ch == 'o') {
      return ch;
    }
    return null;
  }

  static String? _matchConsonant(String s, int i) {
    if (i + 1 < s.length) {
      final two = s.substring(i, i + 2);
      if (_indicConsonants.containsKey(two)) return two;
    }
    final one = s[i];
    if (_indicConsonants.containsKey(one)) return one;
    return null;
  }

  static String _toIndic(
    String s,
    _IndicScript script, {
    bool isAssamese = false,
    bool dropInherentFinalA = false,
    bool isTamil = false,
    bool isMalayalam = false,
  }) {
    final out = StringBuffer();
    var i = 0;
    while (i < s.length) {
      final v = _matchVowel(s, i);
      if (v != null) {
        out.write(script.vowels[v]!);
        i += v.length;
        continue;
      }
      final cRaw = _matchConsonant(s, i);
      if (cRaw != null) {
        final key = _indicConsonants[cRaw]!;
        var glyph = script.consonants[key]!;
        if (isAssamese && key == 'r') glyph = 'ৰ';
        if (isAssamese && key == 'v') glyph = 'ৱ';
        if (isTamil && key == 'n' && i > 0) glyph = 'ன';
        i += cRaw.length;

        if (i < s.length) {
          final nextV = _matchVowel(s, i);
          if (nextV != null) {
            out.write(glyph);
            out.write(script.matras[nextV]!);
            i += nextV.length;
          } else {
            out.write(glyph);
            // Only add virama if followed by another consonant (conjunct)
            if (_matchConsonant(s, i) != null) {
              out.write(script.virama);
            }
          }
        } else {
          if (isMalayalam && key == 'n') {
            out.write('ൻ');
          } else {
            out.write(glyph);
            if (dropInherentFinalA) {
              out.write(script.virama);
            }
          }
        }
        continue;
      }
      out.write(s[i]);
      i++;
    }
    return out.toString();
  }

  static String _toCyrillic(String s) {
    const pairs = {'sh': 'ш', 'ch': 'ч', 'zh': 'ж', 'kh': 'х', 'ya': 'я', 'yu': 'ю', 'yo': 'ё'};
    const chars = {
      'a': 'а', 'b': 'б', 'c': 'к', 'd': 'д', 'e': 'е', 'f': 'ф', 'g': 'г',
      'h': 'х', 'i': 'и', 'j': 'дж', 'k': 'к', 'l': 'л', 'm': 'м', 'n': 'н',
      'o': 'о', 'p': 'п', 'q': 'к', 'r': 'р', 's': 'с', 't': 'т', 'u': 'у',
      'v': 'в', 'w': 'в', 'x': 'кс', 'y': 'й', 'z': 'з',
    };
    final out = StringBuffer();
    var i = 0;
    while (i < s.length) {
      if (i + 1 < s.length && pairs.containsKey(s.substring(i, i + 2))) {
        out.write(pairs[s.substring(i, i + 2)]);
        i += 2;
      } else {
        out.write(chars[s[i]] ?? s[i]);
        i++;
      }
    }
    final res = out.toString();
    return res.isEmpty ? res : res[0].toUpperCase() + res.substring(1);
  }

  static String _toArabic(String s) {
    const pairs = {'sh': 'ش', 'ch': 'تش', 'kh': 'خ', 'gh': 'غ', 'th': 'ث'};
    const chars = {
      'a': 'ا', 'b': 'ب', 'c': 'ك', 'd': 'د', 'e': 'ي', 'f': 'ف', 'g': 'ج',
      'h': 'ه', 'i': 'ي', 'j': 'ج', 'k': 'ك', 'l': 'ل', 'm': 'م', 'n': 'ن',
      'o': 'و', 'p': 'ب', 'q': 'ق', 'r': 'ر', 's': 'س', 't': 'ت', 'u': 'و',
      'v': 'ف', 'w': 'و', 'x': 'كس', 'y': 'ي', 'z': 'ز',
    };
    final out = StringBuffer();
    var i = 0;
    while (i < s.length) {
      if (i + 1 < s.length && pairs.containsKey(s.substring(i, i + 2))) {
        out.write(pairs[s.substring(i, i + 2)]);
        i += 2;
      } else {
        out.write(chars[s[i]] ?? s[i]);
        i++;
      }
    }
    return out.toString();
  }

  static String _toKatakana(String s) {
    const map = {
      'ka': 'カ', 'ki': 'キ', 'ku': 'ク', 'ke': 'ケ', 'ko': 'コ',
      'sa': 'サ', 'shi': 'シ', 'su': 'ス', 'se': 'セ', 'so': 'ソ',
      'ta': 'タ', 'chi': 'チ', 'tsu': 'ツ', 'te': 'テ', 'to': 'ト',
      'na': 'ナ', 'ni': 'ニ', 'nu': 'ヌ', 'ne': 'ネ', 'no': 'ノ',
      'ha': 'ハ', 'hi': 'ヒ', 'fu': 'フ', 'he': 'ヘ', 'ho': 'ホ',
      'ma': 'マ', 'mi': 'ミ', 'mu': 'ム', 'me': 'メ', 'mo': 'モ',
      'ya': 'ヤ', 'yu': 'ユ', 'yo': 'ヨ',
      'ra': 'ラ', 'ri': 'リ', 'ru': 'ル', 're': 'レ', 'ro': 'ロ',
      'wa': 'ワ', 'ga': 'ガ', 'gi': 'ギ', 'gu': 'グ', 'ge': 'ゲ', 'go': 'ゴ',
      'za': 'ザ', 'ji': 'ジ', 'zu': 'ズ', 'ze': 'ゼ', 'zo': 'ゾ',
      'da': 'ダ', 'de': 'デ', 'do': 'ド',
      'ba': 'バ', 'bi': 'ビ', 'bu': 'ブ', 'be': 'ベ', 'bo': 'ボ',
      'pa': 'パ', 'pi': 'ピ', 'pu': 'プ', 'pe': 'ペ', 'po': 'ポ',
    };
    const single = {
      'a': 'ア', 'i': 'イ', 'u': 'ウ', 'e': 'エ', 'o': 'オ',
      'n': 'ン', 'k': 'ク', 's': 'ス', 't': 'ト', 'm': 'ム',
      'r': 'ル', 'l': 'ル', 'b': 'ブ', 'p': 'プ', 'g': 'グ', 'd': 'ド',
      'y': 'ヤ', 'h': 'フ', 'f': 'フ', 'v': 'ヴ', 'j': 'ジ', 'z': 'ズ',
    };
    final out = StringBuffer();
    var i = 0;
    while (i < s.length) {
      String? matched;
      for (final len in [3, 2]) {
        if (i + len <= s.length) {
          final sub = s.substring(i, i + len);
          if (map.containsKey(sub)) {
            out.write(map[sub]);
            i += len;
            matched = sub;
            break;
          }
        }
      }
      if (matched == null) {
        out.write(single[s[i]] ?? s[i]);
        i++;
      }
    }
    return out.toString();
  }

  static String _toMeitei(String s) {
    const chars = {
      'a': 'ꯑ', 'b': 'ꯕ', 'c': 'ꯆ', 'd': 'ꯗ', 'e': 'ꯑꯦ', 'f': 'ꯐ', 'g': 'ꯒ',
      'h': 'ꯍ', 'i': 'ꯏ', 'j': 'ꯖ', 'k': 'ꯀ', 'l': 'ꯂ', 'm': 'ꯃ', 'n': 'ꯅ',
      'o': 'ꯑꯣ', 'p': 'ꯄ', 'q': 'ꯀ', 'r': 'ꯔ', 's': 'ꯁ', 't': 'ꯇ', 'u': 'ꯎ',
      'v': 'ꯕ', 'w': 'ꯋ', 'x': 'ꯀꯁ', 'y': 'ꯌ', 'z': 'ꯖ',
    };
    return s.split('').map((c) => chars[c] ?? c).join();
  }

  static String _toOlChiki(String s) {
    const chars = {
      'a': 'ᱟ', 'b': 'ᱵ', 'c': 'ᱪ', 'd': 'ᱫ', 'e': 'ᱮ', 'f': 'ᱯᱷ', 'g': 'ᱜ',
      'h': 'ᱦ', 'i': 'ᱤ', 'j': 'ᱡ', 'k': 'ᱠ', 'l': 'ᱞ', 'm': 'ᱢ', 'n': 'ᱱ',
      'o': 'ᱳ', 'p': 'ᱯ', 'q': 'ᱠ', 'r': 'ᱨ', 's': 'ᱥ', 't': 'ᱛ', 'u': 'ᱩ',
      'v': 'ᱵᱷ', 'w': 'ᱣ', 'x': 'ᱠᱥ', 'y': 'ᱭ', 'z': 'ᱡ',
    };
    return s.split('').map((c) => chars[c] ?? c).join();
  }
}

class _IndicScript {
  final Map<String, String> vowels;
  final Map<String, String> matras;
  final Map<String, String> consonants;
  final String virama;

  const _IndicScript({
    required this.vowels,
    required this.matras,
    required this.consonants,
    required this.virama,
  });
}
