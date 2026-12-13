/// Text made comparable: accents put together, and names folded for search.
library;

import 'latin_table.dart';

/// Puts each Latin letter followed by combining marks together into the
/// accented letter they are, where Unicode has one ("é" → "é").
///
/// What has no precomposed letter is left as it is.
String composeLatin(String text) {
  final runes = text.runes.toList();
  final out = <int>[];
  for (final rune in runes) {
    if (out.isNotEmpty && _isCombining(rune)) {
      final composed = latinCompositions[out.last << 16 | rune];
      if (composed != null) {
        out[out.length - 1] = composed;
        continue;
      }
    }
    out.add(rune);
  }
  return String.fromCharCodes(out);
}

bool _isCombining(int rune) =>
    (rune >= 0x0300 && rune <= 0x036F) || (rune >= 0xFE20 && rune <= 0xFE2F);

/// [text] in lower case, with accents and combining marks taken off and
/// special letters written out ("Größe" → "grosse", "Ĳsselstein" →
/// "ijsselstein"), for searching.
String foldForSearch(String text) {
  final out = StringBuffer();
  for (final rune in composeLatin(text).runes) {
    if (_isCombining(rune)) continue;
    final fold = latinFolds[rune];
    if (fold != null) {
      out.write(fold);
    } else {
      out.write(String.fromCharCode(rune).toLowerCase());
    }
  }
  return out.toString();
}

/// The words of [text], folded for search, without punctuation.
List<String> searchWords(String text) =>
    foldForSearch(text)
        .split(RegExp("[^a-z0-9\\u00C0-\\uFFFF']+"))
        .map((w) => w.replaceAll("'", ''))
        .where((w) => w.isNotEmpty)
        .toList();

/// A key under which spellings of a Dutch or German name that are read
/// alike are one: "Dijkstra" and "Dykstra", "Graeff" and "Graaf",
/// "Hoogh" and "Hoog", "Philips" and "Filips", "Cornelisz" and "Cornelis".
///
/// Old Dutch records spell the same family many ways; this is how a search
/// for one finds the others. It is not a phonetic code: it only folds the
/// spellings that clerks used for one sound.
String nameKey(String name) {
  var s = foldForSearch(name).replaceAll(RegExp('[^a-z]'), '');
  if (s.isEmpty) return s;
  const rules = <(String, String)>[
    ('sch', 's'), // Schmidt ~ Smidt
    ('ph', 'f'),
    ('th', 't'),
    ('dt', 't'),
    ('ck', 'k'),
    ('gh', 'g'),
    ('ch', 'g'), // Dutch ch and g are one sound
    ('ae', 'a'),
    ('aa', 'a'),
    ('uy', 'ui'),
    ('ey', 'ij'),
    ('ei', 'ij'),
    ('y', 'ij'),
    ('uij', 'ui'),
    ('ou', 'au'),
    ('oe', 'u'),
    ('ue', 'u'),
    ('ee', 'e'),
    ('oo', 'o'),
    ('uu', 'u'),
    ('c', 'k'),
    ('z', 's'),
  ];
  for (final (from, to) in rules) {
    s = s.replaceAll(from, to);
  }
  // Patronymics: Cornelisz., Jansen, Pieterse, Pietersdr — the endings
  // clerks wrote as they pleased. (`ch` is `g` by now, `z` is `s`.)
  s = s
      .replaceFirst(RegExp(r's?d(r|ogter)$'), 's')
      .replaceFirst(RegExp(r's(e|en|s)$'), 's');
  // Doubled letters, as after the rules above.
  final out = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && s[i] == s[i - 1]) continue;
    out.write(s[i]);
  }
  return out.toString();
}
