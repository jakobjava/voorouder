/// A GEDCOM file's bytes as text, in whichever character set it was
/// written.
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:voorouder_core/voorouder_core.dart';

/// The text of a GEDCOM file, and the character set it was read as.
///
/// A byte-order mark decides; else the header's `CHAR` line: `UTF-8`,
/// `UNICODE` (UTF-16), `ANSEL`, or `ASCII`, `ANSI` and anything else read
/// as Windows-1252, which is what programs that say ASCII mostly wrote.
/// Bytes that are not valid UTF-8 in a file that says it is UTF-8 are read
/// as Windows-1252 instead.
(String, String) decodeGedcom(Uint8List bytes) {
  if (bytes.length >= 3 &&
      bytes[0] == 0xEF &&
      bytes[1] == 0xBB &&
      bytes[2] == 0xBF) {
    return (_utf8OrAnsi(bytes.sublist(3)), 'UTF-8');
  }
  if (bytes.length >= 2 && bytes[0] == 0xFF && bytes[1] == 0xFE) {
    return (_utf16(bytes.sublist(2), little: true), 'UTF-16');
  }
  if (bytes.length >= 2 && bytes[0] == 0xFE && bytes[1] == 0xFF) {
    return (_utf16(bytes.sublist(2), little: false), 'UTF-16');
  }
  // UTF-16 without a mark: "0 HEAD" with zeros between.
  if (bytes.length >= 2 && bytes[0] == 0x30 && bytes[1] == 0x00) {
    return (_utf16(bytes, little: true), 'UTF-16');
  }
  if (bytes.length >= 2 && bytes[0] == 0x00 && bytes[1] == 0x30) {
    return (_utf16(bytes, little: false), 'UTF-16');
  }

  final head = latin1.decode(
    bytes.sublist(0, bytes.length < 4096 ? bytes.length : 4096),
  );
  final declared = RegExp(
    r'^\s*1\s+CHAR\s+(\S+)',
    multiLine: true,
  ).firstMatch(head)?.group(1)?.toUpperCase();
  switch (declared) {
    case 'ANSEL':
      return (decodeAnsel(bytes), 'ANSEL');
    case 'UTF-8' || 'UTF8' || null:
      return (_utf8OrAnsi(bytes), 'UTF-8');
    default:
      return (decodeWindows1252(bytes), declared);
  }
}

String _utf8OrAnsi(List<int> bytes) {
  try {
    return utf8.decode(bytes);
  } on FormatException {
    return decodeWindows1252(bytes);
  }
}

String _utf16(List<int> bytes, {required bool little}) {
  final units = <int>[];
  for (var i = 0; i + 1 < bytes.length; i += 2) {
    units.add(
      little ? bytes[i] | bytes[i + 1] << 8 : bytes[i] << 8 | bytes[i + 1],
    );
  }
  return String.fromCharCodes(units);
}

/// The characters Windows-1252 has where Latin-1 has control codes.
const Map<int, int> _cp1252 = <int, int>{
  0x80: 0x20AC, 0x82: 0x201A, 0x83: 0x0192, 0x84: 0x201E, 0x85: 0x2026, //
  0x86: 0x2020, 0x87: 0x2021, 0x88: 0x02C6, 0x89: 0x2030, 0x8A: 0x0160,
  0x8B: 0x2039, 0x8C: 0x0152, 0x8E: 0x017D, 0x91: 0x2018, 0x92: 0x2019,
  0x93: 0x201C, 0x94: 0x201D, 0x95: 0x2022, 0x96: 0x2013, 0x97: 0x2014,
  0x98: 0x02DC, 0x99: 0x2122, 0x9A: 0x0161, 0x9B: 0x203A, 0x9C: 0x0153,
  0x9E: 0x017E, 0x9F: 0x0178,
};

String decodeWindows1252(List<int> bytes) =>
    String.fromCharCodes(bytes.map((b) => _cp1252[b] ?? b));

/// ANSEL's characters above ASCII that are letters and signs of their own.
const Map<int, int> _anselSpacing = <int, int>{
  0xA1: 0x0141, 0xA2: 0x00D8, 0xA3: 0x0110, 0xA4: 0x00DE, 0xA5: 0x00C6, //
  0xA6: 0x0152, 0xA7: 0x02B9, 0xA8: 0x00B7, 0xA9: 0x266D, 0xAA: 0x00AE,
  0xAB: 0x00B1, 0xAC: 0x01A0, 0xAD: 0x01AF, 0xAE: 0x02BC, 0xB0: 0x02BB,
  0xB1: 0x0142, 0xB2: 0x00F8, 0xB3: 0x0111, 0xB4: 0x00FE, 0xB5: 0x00E6,
  0xB6: 0x0153, 0xB7: 0x02BA, 0xB8: 0x0131, 0xB9: 0x00A3, 0xBA: 0x00F0,
  0xBC: 0x01A1, 0xBD: 0x01B0, 0xBE: 0x25A1, 0xBF: 0x25A0, 0xC0: 0x00B0,
  0xC1: 0x2113, 0xC2: 0x2117, 0xC3: 0x00A9, 0xC4: 0x266F, 0xC5: 0x00BF,
  0xC6: 0x00A1, 0xC7: 0x00DF, 0xC8: 0x20AC, 0xCD: 0x0065, 0xCE: 0x006F,
  0xCF: 0x00DF,
};

/// ANSEL's combining marks, which come before the letter they go on.
const Map<int, int> _anselCombining = <int, int>{
  0xE0: 0x0309, 0xE1: 0x0300, 0xE2: 0x0301, 0xE3: 0x0302, 0xE4: 0x0303, //
  0xE5: 0x0304, 0xE6: 0x0306, 0xE7: 0x0307, 0xE8: 0x0308, 0xE9: 0x030C,
  0xEA: 0x030A, 0xEB: 0xFE20, 0xEC: 0xFE21, 0xED: 0x0315, 0xEE: 0x030B,
  0xEF: 0x0310, 0xF0: 0x0327, 0xF1: 0x0328, 0xF2: 0x0323, 0xF3: 0x0324,
  0xF4: 0x0325, 0xF5: 0x0333, 0xF6: 0x0332, 0xF7: 0x0326, 0xF8: 0x031C,
  0xF9: 0x032E, 0xFA: 0xFE22, 0xFB: 0xFE23, 0xFE: 0x0313,
};

/// Reads ANSEL (ANSI Z39.47), the character set of GEDCOM 5.5 and older
/// genealogy programs, putting each accent with its letter.
String decodeAnsel(List<int> bytes) {
  final out = <int>[];
  final marks = <int>[];
  for (final b in bytes) {
    final mark = _anselCombining[b];
    if (mark != null) {
      marks.add(mark);
      continue;
    }
    out.add(b < 0x80 ? b : (_anselSpacing[b] ?? 0xFFFD));
    // The marks went before the letter in ANSEL; in Unicode they follow.
    out.addAll(marks);
    marks.clear();
  }
  out.addAll(marks);
  return composeLatin(String.fromCharCodes(out));
}
