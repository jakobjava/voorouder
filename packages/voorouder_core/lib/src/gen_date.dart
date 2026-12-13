/// Dates as genealogy knows them: approximate, bounded, ranged, or only
/// words.
library;

import 'package:meta/meta.dart';

/// The calendar a date was written in.
enum Calendar { gregorian, julian }

/// What a date says about when something happened.
enum DateKind {
  /// On that day, in that month or in that year.
  exact,

  /// About then ("ABT", "ca.").
  about,

  /// Worked out from other dates ("CAL", "berekend").
  calculated,

  /// Guessed ("EST", "geschat").
  estimated,

  /// Before then ("BEF", "vóór").
  before,

  /// After then ("AFT", "na").
  after,

  /// Some time between two dates ("BET … AND …").
  between,

  /// A state that began then ("FROM …").
  from,

  /// A state that ended then ("TO …").
  to,

  /// A state from one date to another ("FROM … TO …").
  fromTo,

  /// Only words: no date the computer can place.
  phrase,
}

/// One day, month or year in a [GenDate].
@immutable
final class DatePart {
  const DatePart(
    this.year, {
    this.month,
    this.day,
    this.dualYear = false,
    this.calendar = Calendar.gregorian,
  });

  final int year;

  /// 1 to 12, or null for a year alone.
  final int? month;

  /// 1 to 31, or null for a month or year alone.
  final int? day;

  /// Written as "1750/51": a date between 1 January and 24 March in the
  /// years when the year began on 25 March, [year] being the old style's.
  final bool dualYear;

  final Calendar calendar;

  /// The first day this can be, as a Julian day number.
  int get earliest => _jdn(year, month ?? 1, day ?? 1);

  /// The last day this can be, as a Julian day number.
  int get latest {
    final y = dualYear ? year + 1 : year;
    final m = month ?? 12;
    return _jdn(y, m, day ?? _daysIn(y, m, calendar));
  }

  int _jdn(int y, int m, int d) => calendar == Calendar.julian
      ? julianToJdn(y, m, d)
      : gregorianToJdn(y, m, d);

  /// As GEDCOM writes it: `5 MAR 1750/51`.
  String get gedcom {
    final b = StringBuffer();
    if (day != null) b.write('$day ');
    if (month != null) b.write('${_gedcomMonths[month! - 1]} ');
    b.write(_yearText);
    return b.toString();
  }

  /// As a Dutch reader reads it: `5 maart 1750/51`.
  String get dutch {
    final b = StringBuffer();
    if (day != null) b.write('$day ');
    if (month != null) b.write('${dutchMonths[month! - 1]} ');
    b.write(_yearText);
    return b.toString();
  }

  String get _yearText {
    if (!dualYear) return '$year';
    final next = (year + 1) % 100;
    return '$year/${next.toString().padLeft(2, '0')}';
  }

  @override
  bool operator ==(Object other) =>
      other is DatePart &&
      other.year == year &&
      other.month == month &&
      other.day == day &&
      other.dualYear == dualYear &&
      other.calendar == calendar;

  @override
  int get hashCode => Object.hash(year, month, day, dualYear, calendar);
}

/// A date in a family tree.
///
/// Records seldom give a day: they give a year, "about" a year, a year
/// worked out from an age, "before" the date of a later record, or words.
/// A [GenDate] keeps what was said, writes it back as it was said
/// ([gedcom]), and places it in time as well as it can ([earliest],
/// [latest], [sortKey]) so that lives can be ordered and ages worked out.
@immutable
final class GenDate implements Comparable<GenDate> {
  const GenDate._(this.kind, this.first, this.second, this.phrase);

  /// A day, month or year.
  const GenDate.exact(DatePart part) : this._(DateKind.exact, part, null, null);

  /// [year], [month] and [day] in the Gregorian calendar.
  GenDate.ymd(int year, [int? month, int? day])
    : this._(
        DateKind.exact,
        DatePart(year, month: month, day: day),
        null,
        null,
      );

  /// Only words.
  const GenDate.phrase(String words)
    : this._(DateKind.phrase, null, null, words);

  final DateKind kind;

  /// The date; for [DateKind.to] the date it ended; null for a phrase.
  final DatePart? first;

  /// The second date of [DateKind.between] and [DateKind.fromTo].
  final DatePart? second;

  /// Words that go with the date, or are all of it.
  final String? phrase;

  /// Reads a date written in GEDCOM, or as people write them in Dutch,
  /// German or English: `ABT 1725`, `about 1725`, `ca. 1725`,
  /// `10 februari 2009`, `10-02-2009`, `tussen 1840 en 1845`, `1750/51`.
  ///
  /// Never fails: what cannot be read becomes a [DateKind.phrase] of the
  /// words as they were. Returns null for empty text.
  static GenDate? parse(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return null;
    return _DateReader(trimmed).read() ?? GenDate.phrase(_unbracket(trimmed));
  }

  /// The date as GEDCOM 5.5.1 writes it, which is also how voorouder's
  /// files keep it: `ABT 1725`, `BET 1840 AND 1845`, `(in de winter)`.
  /// A Julian date starts with `JULIAN`, as in GEDCOM 7.
  String get gedcom {
    if (kind == DateKind.phrase) return '($phrase)';
    final b = StringBuffer();
    String part(DatePart p) =>
        p.calendar == Calendar.julian ? 'JULIAN ${p.gedcom}' : p.gedcom;
    switch (kind) {
      case DateKind.exact:
        b.write(phrase == null ? part(first!) : 'INT ${part(first!)}');
      case DateKind.about:
        b.write('ABT ${part(first!)}');
      case DateKind.calculated:
        b.write('CAL ${part(first!)}');
      case DateKind.estimated:
        b.write('EST ${part(first!)}');
      case DateKind.before:
        b.write('BEF ${part(first!)}');
      case DateKind.after:
        b.write('AFT ${part(first!)}');
      case DateKind.between:
        b.write('BET ${part(first!)} AND ${part(second!)}');
      case DateKind.from:
        b.write('FROM ${part(first!)}');
      case DateKind.to:
        b.write('TO ${part(first!)}');
      case DateKind.fromTo:
        b.write('FROM ${part(first!)} TO ${part(second!)}');
      case DateKind.phrase:
        break;
    }
    if (phrase != null) b.write(' ($phrase)');
    return b.toString();
  }

  /// The date as GEDCOM 5.5.1 itself writes it, for files other programs
  /// read: a Julian date marked `@#DJULIAN@`, and a phrase beside a date
  /// only after `INT`, where 5.5.1 allows one.
  String get gedcom551 {
    final text = gedcom.replaceAll('JULIAN ', '@#DJULIAN@ ');
    if (phrase == null || kind == DateKind.phrase || kind == DateKind.exact) {
      return text;
    }
    // "ABT 1725 (naar zeggen)": 5.5.1 takes the date, the phrase is lost
    // to it — kept as the date's words instead.
    return text.replaceFirst(RegExp(r' \([^)]*\)$'), '');
  }

  /// The date as a Dutch reader reads it: `ca. 1725`, `10 februari 2009`,
  /// `tussen 1840 en 1845`.
  String get dutch {
    if (kind == DateKind.phrase) return phrase!;
    final julian =
        first?.calendar == Calendar.julian ||
        second?.calendar == Calendar.julian;
    final a = first!.dutch;
    final text = switch (kind) {
      DateKind.exact => a,
      DateKind.about => 'ca. $a',
      DateKind.calculated => 'berekend $a',
      DateKind.estimated => 'geschat $a',
      DateKind.before => 'vóór $a',
      DateKind.after => 'na $a',
      DateKind.between => 'tussen $a en ${second!.dutch}',
      DateKind.from => 'vanaf $a',
      DateKind.to => 'tot $a',
      DateKind.fromTo => 'van $a tot ${second!.dutch}',
      DateKind.phrase => '',
    };
    final b = StringBuffer(text);
    if (julian) b.write(' (juliaans)');
    if (phrase != null) b.write(' ($phrase)');
    return b.toString();
  }

  /// The first day this can mean, as a Julian day number; null when it is
  /// open towards the past ("before") or only words.
  int? get earliest => switch (kind) {
    DateKind.phrase || DateKind.before || DateKind.to => null,
    _ => first!.earliest,
  };

  /// The last day this can mean, as a Julian day number; null when it is
  /// open towards the future ("after") or only words.
  int? get latest => switch (kind) {
    DateKind.phrase || DateKind.after || DateKind.from => null,
    DateKind.between || DateKind.fromTo => second!.latest,
    _ => first!.latest,
  };

  /// Where this date sorts among others, as a Julian day number: the first
  /// day it names. Null for words alone, which sort last.
  int? get sortKey => first?.earliest;

  /// The year this is in, or near; the middle of a range.
  int? get year {
    final a = first;
    if (a == null) return null;
    final b = second;
    if (b == null) return a.year;
    return (a.year + b.year) ~/ 2;
  }

  /// Whether a computer can place this date in time.
  bool get isPlaced => kind != DateKind.phrase;

  @override
  int compareTo(GenDate other) {
    final a = sortKey;
    final b = other.sortKey;
    if (a == null) return b == null ? 0 : 1;
    if (b == null) return -1;
    return a.compareTo(b);
  }

  @override
  bool operator ==(Object other) =>
      other is GenDate &&
      other.kind == kind &&
      other.first == first &&
      other.second == second &&
      other.phrase == phrase;

  @override
  int get hashCode => Object.hash(kind, first, second, phrase);

  @override
  String toString() => gedcom;
}

String _unbracket(String text) => text.startsWith('(') && text.endsWith(')')
    ? text.substring(1, text.length - 1).trim()
    : text;

const List<String> _gedcomMonths = <String>[
  'JAN', 'FEB', 'MAR', 'APR', 'MAY', 'JUN', //
  'JUL', 'AUG', 'SEP', 'OCT', 'NOV', 'DEC',
];

/// The months' names in Dutch.
const List<String> dutchMonths = <String>[
  'januari', 'februari', 'maart', 'april', 'mei', 'juni', //
  'juli', 'augustus', 'september', 'oktober', 'november', 'december',
];

/// Month names and abbreviations in GEDCOM, English, Dutch and German, as
/// lower-case words without a full stop.
const Map<String, int> _monthWords = <String, int>{
  'jan': 1, 'january': 1, 'januari': 1, 'januar': 1, 'jänner': 1, //
  'feb': 2, 'february': 2, 'februari': 2, 'februar': 2, 'febr': 2,
  'mar': 3, 'march': 3, 'maart': 3, 'mrt': 3, 'märz': 3, 'maerz': 3,
  'mär': 3,
  'apr': 4, 'april': 4,
  'may': 5, 'mei': 5, 'mai': 5,
  'jun': 6, 'june': 6, 'juni': 6,
  'jul': 7, 'july': 7, 'juli': 7,
  'aug': 8, 'august': 8, 'augustus': 8,
  'sep': 9, 'sept': 9, 'september': 9,
  'oct': 10, 'october': 10, 'okt': 10, 'oktober': 10,
  'nov': 11, 'november': 11,
  'dec': 12, 'december': 12, 'dez': 12, 'dezember': 12,
};

const Map<String, DateKind> _prefixWords = <String, DateKind>{
  'abt': DateKind.about, 'about': DateKind.about, 'ca': DateKind.about, //
  'c': DateKind.about, 'circa': DateKind.about, 'omstreeks': DateKind.about,
  'omstr': DateKind.about, 'rond': DateKind.about, 'approx': DateKind.about,
  'um': DateKind.about, 'etwa': DateKind.about,
  'cal': DateKind.calculated, 'calculated': DateKind.calculated,
  'berekend': DateKind.calculated, 'ber': DateKind.calculated,
  'est': DateKind.estimated, 'estimated': DateKind.estimated,
  'geschat': DateKind.estimated,
  'bef': DateKind.before, 'before': DateKind.before, 'voor': DateKind.before,
  'vóór': DateKind.before, 'vor': DateKind.before,
  'aft': DateKind.after, 'after': DateKind.after, 'na': DateKind.after,
  'nach': DateKind.after,
  'bet': DateKind.between, 'between': DateKind.between,
  'btw': DateKind.between, 'tussen': DateKind.between,
  'zwischen': DateKind.between,
  'from': DateKind.from, 'van': DateKind.from, 'vanaf': DateKind.from,
  'von': DateKind.from, 'ab': DateKind.from,
  'to': DateKind.to, 'tot': DateKind.to, 'bis': DateKind.to,
  'int': DateKind.exact,
};

const Set<String> _andWords = <String>{'and', 'en', 'und', '-'};
const Set<String> _toWords = <String>{'to', 'tot', 'bis', '-'};

/// Reads one date; returns null when the words are not a date, which
/// [GenDate.parse] then keeps as a phrase.
final class _DateReader {
  _DateReader(this.text);

  final String text;
  late List<String> _tokens;
  var _at = 0;

  /// Every part is Julian, as a trailing "(juliaans)" says.
  var _julian = false;

  GenDate? read() {
    var body = text;
    String? phrase;
    // A phrase in brackets at the end: `INT 1725 (from his age)`.
    final bracket = RegExp(r'\(([^)]*)\)\s*$').firstMatch(body);
    if (bracket != null) {
      phrase = bracket.group(1)!.trim();
      body = body.substring(0, bracket.start).trim();
      if (body.isEmpty) return GenDate.phrase(phrase);
    }
    // "5 maart 1700 (juliaans)", as GenDate.dutch writes a Julian date.
    if (phrase != null &&
        const <String>{
          'juliaans',
          'julian',
          'julianisch',
        }.contains(phrase.toLowerCase())) {
      phrase = null;
      _julian = true;
    }
    _tokens = _tokenize(body);
    if (_tokens.isEmpty) return null;

    var kind = DateKind.exact;
    final prefix = _prefixWords[_tokens.first];
    if (prefix != null) {
      kind = prefix;
      _at++;
    }
    // "vanaf" and "van" both mean from; "int" is exact with words.
    final a = _part();
    if (a == null) return null;
    DatePart? b;
    if (kind == DateKind.between) {
      if (!_take(_andWords)) return null;
      b = _part();
      if (b == null) return null;
    } else if (kind == DateKind.from && _take(_toWords)) {
      kind = DateKind.fromTo;
      b = _part();
      if (b == null) return null;
    } else if (kind == DateKind.exact && _take(const <String>{'-'})) {
      // `1840-1845`, a range written as people write one.
      kind = DateKind.between;
      b = _part();
      if (b == null) return null;
    }
    if (_at != _tokens.length) return null;
    if (b != null && b.latest < a.earliest) return null;
    return GenDate._(kind, a, b, phrase);
  }

  bool _take(Set<String> words) {
    if (_at < _tokens.length && words.contains(_tokens[_at])) {
      _at++;
      return true;
    }
    return false;
  }

  /// `[calendar] [day] [month] year`, or a numeric date.
  DatePart? _part() {
    var calendar = _julian ? Calendar.julian : Calendar.gregorian;
    if (_at < _tokens.length) {
      final t = _tokens[_at];
      if (t == '@#djulian@' || t == 'julian' || t == 'juliaans') {
        calendar = Calendar.julian;
        _at++;
      } else if (t == '@#dgregorian@' || t == 'gregorian') {
        _at++;
      } else if (t.startsWith('@#') || t == 'hebrew' || t == 'french_r') {
        return null; // Hebrew and French Republican dates stay words.
      }
    }
    if (_at >= _tokens.length) return null;

    final numeric = _numeric(_tokens[_at], calendar);
    if (numeric != null) {
      _at++;
      return numeric;
    }

    int? day;
    int? month;
    final t0 = _tokens[_at];
    if (RegExp(r'^\d{1,2}$').hasMatch(t0) && _at + 2 <= _tokens.length) {
      final m = _at + 1 < _tokens.length ? _monthWords[_tokens[_at + 1]] : null;
      if (m != null) {
        day = int.parse(t0);
        month = m;
        _at += 2;
      }
    }
    if (month == null) {
      final m = _monthWords[_tokens[_at]];
      if (m != null) {
        month = m;
        _at++;
      }
    }
    if (_at >= _tokens.length) return null;
    final year = _year(_tokens[_at]);
    if (year == null) return null;
    _at++;
    return _make(year.$1, month, day, year.$2, calendar);
  }

  /// `1725`, or `1750/51` and `1750/1751`, the years of a dual date.
  (int, bool)? _year(String t) {
    final m = RegExp(r'^(\d{1,4})(?:/(\d{2}|\d{4}))?$').firstMatch(t);
    if (m == null) return null;
    final year = int.parse(m.group(1)!);
    final second = m.group(2);
    if (second == null) return (year, false);
    final next = second.length == 2
        ? year - year % 100 + int.parse(second)
        : int.parse(second);
    final wraps = second.length == 2 && next < year;
    if ((wraps ? next + 100 : next) != year + 1) return null;
    return (year, true);
  }

  /// `10-02-2009`, `10.2.2009`, `10/02/2009` (day first, as in Dutch), or
  /// `2009-02-10`.
  DatePart? _numeric(String t, Calendar calendar) {
    final dmy = RegExp(r'^(\d{1,2})[-./](\d{1,2})[-./](\d{4})$').firstMatch(t);
    if (dmy != null) {
      return _make(
        int.parse(dmy.group(3)!),
        int.parse(dmy.group(2)!),
        int.parse(dmy.group(1)!),
        false,
        calendar,
      );
    }
    final ymd = RegExp(r'^(\d{4})-(\d{1,2})-(\d{1,2})$').firstMatch(t);
    if (ymd != null) {
      return _make(
        int.parse(ymd.group(1)!),
        int.parse(ymd.group(2)!),
        int.parse(ymd.group(3)!),
        false,
        calendar,
      );
    }
    final ym = RegExp(r'^(\d{4})-(\d{1,2})$').firstMatch(t);
    if (ym != null) {
      return _make(
        int.parse(ym.group(1)!),
        int.parse(ym.group(2)!),
        null,
        false,
        calendar,
      );
    }
    return null;
  }

  DatePart? _make(int year, int? month, int? day, bool dual, Calendar cal) {
    if (year < 1) return null;
    if (month != null && (month < 1 || month > 12)) return null;
    if (day != null) {
      if (month == null) return null;
      if (day < 1 || day > _daysIn(dual ? year + 1 : year, month, cal)) {
        return null;
      }
    }
    return DatePart(
      year,
      month: month,
      day: day,
      dualYear: dual,
      calendar: cal,
    );
  }

  static List<String> _tokenize(String text) {
    final spaced = text
        .toLowerCase()
        .replaceAll(',', ' ')
        // `1840 - 1845`, `1840–1845`: a dash between years is a range.
        .replaceAllMapped(
          RegExp(r'(\d)\s*[–—]\s*(\d)|(\d{4})\s*-\s*(\d{4})'),
          (m) => m.group(1) != null
              ? '${m.group(1)} - ${m.group(2)}'
              : '${m.group(3)} - ${m.group(4)}',
        );
    return spaced
        .split(RegExp(r'\s+'))
        .where((t) => t.isNotEmpty)
        // `ca.`, `abt.`, `febr.`: abbreviations with a full stop, but not
        // the stops inside `10.02.2009`.
        .map(
          (t) => t.endsWith('.') && !t.contains(RegExp(r'\d\.\d'))
              ? t.substring(0, t.length - 1)
              : t,
        )
        .where((t) => t.isNotEmpty)
        .toList();
  }
}

bool _isLeap(int year, Calendar calendar) => calendar == Calendar.julian
    ? year % 4 == 0
    : (year % 4 == 0 && year % 100 != 0) || year % 400 == 0;

int _daysIn(int year, int month, Calendar calendar) => switch (month) {
  2 => _isLeap(year, calendar) ? 29 : 28,
  4 || 6 || 9 || 11 => 30,
  _ => 31,
};

/// The Julian day number of a day in the Gregorian calendar.
int gregorianToJdn(int y, int m, int d) {
  final a = (14 - m) ~/ 12;
  final yy = y + 4800 - a;
  final mm = m + 12 * a - 3;
  return d +
      (153 * mm + 2) ~/ 5 +
      365 * yy +
      yy ~/ 4 -
      yy ~/ 100 +
      yy ~/ 400 -
      32045;
}

/// The Julian day number of a day in the Julian calendar.
int julianToJdn(int y, int m, int d) {
  final a = (14 - m) ~/ 12;
  final yy = y + 4800 - a;
  final mm = m + 12 * a - 3;
  return d + (153 * mm + 2) ~/ 5 + 365 * yy + yy ~/ 4 - 32083;
}

/// The Julian day number of [date]'s day.
int jdnOf(DateTime date) => gregorianToJdn(date.year, date.month, date.day);
