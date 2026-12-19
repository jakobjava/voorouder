/// A tree written out as GEDCOM 5.5.1, in UTF-8: for other programs, for
/// websites that take a family tree, and for keeping.
library;

import 'package:voorouder_core/voorouder_core.dart';

/// What to leave out of an export.
enum ExportPrivacy {
  /// Everyone, as they are.
  everything,

  /// The living and the private as names alone — "Levend" — with nothing
  /// of their lives: as sites that show a tree ask.
  livingAsNames,

  /// The living and the private left out altogether.
  withoutLiving,
}

/// Writes [tree] as a GEDCOM 5.5.1 file in UTF-8.
///
/// Media are written as `OBJE` records naming the files by [mediaPath]
/// (the path of a picture in the tree folder, say), or by their original
/// path. GEDCOM lines kept from an import that voorouder did not read are
/// written back where they came from.
String exportGedcom(
  FamilyTree tree, {
  ExportPrivacy privacy = ExportPrivacy.everything,
  String? Function(Media media)? mediaPath,
  String source = 'voorouder',
  String version = '1.1.0',
  DateTime? at,
}) => _Exporter(
  tree,
  privacy,
  mediaPath,
  source,
  version,
  at ?? DateTime.now(),
).run();

final class _Exporter {
  _Exporter(
    this.tree,
    this.privacy,
    this.mediaPath,
    this.source,
    this.version,
    this.at,
  );

  final FamilyTree tree;
  final ExportPrivacy privacy;
  final String? Function(Media media)? mediaPath;
  final String source;
  final String version;
  final DateTime at;

  final StringBuffer _out = StringBuffer();
  final Map<String, String> _xrefs = <String, String>{};
  late final LivingEstimate _living = LivingEstimate(tree);

  String _xref(Record r) => _xrefs[r.id] ??= switch (r) {
    Person() => '@I${_count('I')}@',
    Family() => '@F${_count('F')}@',
    Source() => '@S${_count('S')}@',
    Repository() => '@R${_count('R')}@',
    Media() => '@O${_count('O')}@',
    _ => '@X${_count('X')}@',
  };

  final Map<String, int> _counts = <String, int>{};
  int _count(String prefix) => _counts[prefix] = (_counts[prefix] ?? 0) + 1;

  bool _hidden(Person p) => p.private || _living.isLiving(p.id);

  /// Whether [p] is written at all.
  bool _included(Person p) =>
      privacy != ExportPrivacy.withoutLiving || !_hidden(p);

  /// Whether [p]'s life is written, more than their name.
  bool _full(Person p) => privacy == ExportPrivacy.everything || !_hidden(p);

  String run() {
    final people = tree.people.where(_included).toList()
      ..sort(comparePeopleForExport);
    final families = tree.all<Family>().where((f) {
      final partners = f.partners
          .map(tree.get<Person>)
          .whereType<Person>()
          .where(_included);
      final children = f.children
          .map((c) => tree.get<Person>(c.personId))
          .whereType<Person>()
          .where(_included);
      return partners.isNotEmpty || children.isNotEmpty;
    }).toList();
    for (final p in people) {
      _xref(p);
    }
    for (final f in families) {
      _xref(f);
    }

    _header();
    for (final p in people) {
      _person(p);
    }
    for (final f in families) {
      _family(f);
    }
    // Sources, repositories and media that what was written uses.
    final sources = <String>{};
    final media = <String>{};
    for (final c in tree.all<Citation>().where((c) => _cited.contains(c.id))) {
      sources.add(c.sourceId);
      media.addAll(c.mediaIds);
    }
    media.addAll(_shownMedia);
    final repositories = <String>{};
    for (final id in sources) {
      final s = tree.get<Source>(id);
      if (s == null) continue;
      _source(s);
      if (s.repositoryId != null) repositories.add(s.repositoryId!);
    }
    for (final id in repositories) {
      final r = tree.get<Repository>(id);
      if (r != null) _repository(r);
    }
    for (final id in media) {
      final m = tree.get<Media>(id);
      if (m != null) _media(m);
    }
    _line(0, 'TRLR');
    return _out.toString();
  }

  final Set<String> _cited = <String>{};
  final Set<String> _shownMedia = <String>{};

  void _header() {
    _line(0, 'HEAD');
    _line(1, 'SOUR', source);
    _line(2, 'VERS', version);
    _line(2, 'NAME', 'voorouder');
    _line(1, 'DATE', _date(at));
    _line(1, 'GEDC');
    _line(2, 'VERS', '5.5.1');
    _line(2, 'FORM', 'LINEAGE-LINKED');
    _line(1, 'CHAR', 'UTF-8');
    _line(1, 'LANG', 'Dutch');
    _line(1, 'SUBM', '@SUBM@');
    _write(0, 'SUBM', null, xref: '@SUBM@');
    _line(1, 'NAME', 'voorouder');
  }

  static const List<String> _months = <String>[
    'JAN', 'FEB', 'MAR', 'APR', 'MAY', 'JUN', //
    'JUL', 'AUG', 'SEP', 'OCT', 'NOV', 'DEC',
  ];

  static String _date(DateTime d) =>
      '${d.day} ${_months[d.month - 1]} ${d.year}';

  void _person(Person p) {
    _write(0, 'INDI', null, xref: _xref(p));
    if (!_full(p)) {
      // A name, and that they live: nothing of their life.
      final n = p.name;
      _line(
        1,
        'NAME',
        '${n.given.isEmpty ? 'Levend' : n.given} /${_surname(n)}/',
      );
      if (p.sex != Sex.unknown) _line(1, 'SEX', p.sex == Sex.male ? 'M' : 'F');
      _line(1, 'RESN', 'privacy');
      _links(p);
      return;
    }
    for (final n in p.names) {
      _name(n);
    }
    _line(1, 'SEX', switch (p.sex) {
      Sex.male => 'M',
      Sex.female => 'F',
      Sex.unknown => 'U',
    });
    if (p.private) _line(1, 'RESN', 'privacy');
    for (final e in p.events) {
      _event(e, family: false);
    }
    _links(p);
    if (p.portraitId != null && tree.contains(p.portraitId!)) {
      _shownMedia.add(p.portraitId!);
      _line(1, 'OBJE', _mediaXref(p.portraitId!));
    }
    for (final m in tree.all<Media>()) {
      if (m.id == p.portraitId) continue;
      if (m.regions.any((r) => r.personId == p.id)) {
        _shownMedia.add(m.id);
        _line(1, 'OBJE', _mediaXref(m.id));
      }
    }
    _citations(1, p.citations);
    _notes(1, p.notes);
    _extra(1, p.origin?.extra);
  }

  String _mediaXref(String id) => _xref(tree[id]!);

  void _links(Person p) {
    for (final (f, link) in tree.parentFamilies(p.id)) {
      if (!_xrefs.containsKey(f.id)) continue;
      _line(1, 'FAMC', _xrefs[f.id]);
      if (link != ChildRelation.birth) {
        _line(2, 'PEDI', switch (link) {
          ChildRelation.adopted => 'adopted',
          ChildRelation.foster => 'foster',
          ChildRelation.step ||
          ChildRelation.guardian ||
          ChildRelation.unknown => 'unknown',
          ChildRelation.birth => 'birth',
        });
      }
    }
    for (final f in tree.familiesOf(p.id)) {
      if (_xrefs.containsKey(f.id)) _line(1, 'FAMS', _xrefs[f.id]);
    }
  }

  static String _surname(PersonName n) =>
      [n.prefix, n.surname].where((s) => s.isNotEmpty).join(' ');

  void _name(PersonName n) {
    final surname = _surname(n);
    final value = <String>[
      if (n.given.isNotEmpty) n.given,
      '/$surname/',
      if (n.suffix.isNotEmpty) n.suffix,
    ].join(' ');
    _line(1, 'NAME', value);
    if (n.type != NameType.birth && n.type != NameType.unknown) {
      _line(2, 'TYPE', switch (n.type) {
        NameType.married => 'married',
        NameType.alias => 'aka',
        NameType.religious => 'religious',
        NameType.adopted => 'adopted',
        NameType.birth || NameType.unknown => 'birth',
      });
    }
    if (n.title.isNotEmpty) _line(2, 'NPFX', n.title);
    if (n.given.isNotEmpty) _line(2, 'GIVN', n.given);
    if (n.nickname.isNotEmpty) _line(2, 'NICK', n.nickname);
    if (n.prefix.isNotEmpty) _line(2, 'SPFX', n.prefix);
    if (n.surname.isNotEmpty) _line(2, 'SURN', n.surname);
    if (n.suffix.isNotEmpty) _line(2, 'NSFX', n.suffix);
    _citations(2, n.citations);
  }

  static const Map<EventType, String> _tags = <EventType, String>{
    EventType.birth: 'BIRT',
    EventType.baptism: 'CHR',
    EventType.death: 'DEAT',
    EventType.burial: 'BURI',
    EventType.cremation: 'CREM',
    EventType.marriage: 'MARR',
    EventType.banns: 'MARB',
    EventType.engagement: 'ENGA',
    EventType.marriageContract: 'MARC',
    EventType.divorce: 'DIV',
    EventType.annulment: 'ANUL',
    EventType.residence: 'RESI',
    EventType.occupation: 'OCCU',
    EventType.education: 'EDUC',
    EventType.religion: 'RELI',
    EventType.emigration: 'EMIG',
    EventType.immigration: 'IMMI',
    EventType.naturalisation: 'NATU',
    EventType.census: 'CENS',
    EventType.probate: 'PROB',
    EventType.will: 'WILL',
    EventType.military: '_MILT',
    EventType.confirmation: 'CONF',
    EventType.firstCommunion: 'FCOM',
    EventType.graduation: 'GRAD',
    EventType.retirement: 'RETI',
    EventType.title: 'TITL',
    EventType.property: 'PROP',
    EventType.description: 'DSCR',
    EventType.nationality: 'NATI',
    EventType.other: 'EVEN',
  };

  /// Attributes, whose value says what: a person's occupation.
  static const Set<EventType> _attributes = <EventType>{
    EventType.occupation, EventType.education, EventType.religion, //
    EventType.title, EventType.property, EventType.description,
    EventType.nationality,
  };

  void _event(Event e, {required bool family}) {
    var tag = _tags[e.type]!;
    if (family &&
        !e.type.isFamily &&
        e.type != EventType.census &&
        e.type != EventType.residence) {
      tag = 'EVEN';
    }
    final value = e.value ?? '';
    final bare =
        e.date == null &&
        e.placeId == null &&
        value.isEmpty &&
        !_attributes.contains(e.type);
    _line(
      1,
      tag,
      value.isNotEmpty ? value : (bare && tag != 'EVEN' ? 'Y' : null),
    );
    final type = e.type == EventType.other || tag == 'EVEN'
        ? (e.label ?? _dutchOrName(e.type))
        : e.label;
    if (type != null && type.isNotEmpty) _line(2, 'TYPE', type);
    if (e.date != null) _line(2, 'DATE', e.date!.gedcom551);
    final phrase = e.date?.phrase;
    if (phrase != null &&
        e.date!.kind != DateKind.phrase &&
        e.date!.kind != DateKind.exact) {
      // What 5.5.1 cannot say beside the date, said in a note.
      _line(2, 'NOTE', 'Datum: $phrase');
    }
    if (e.placeId != null) _place(2, e.placeId!);
    if (e.age != null) _line(2, 'AGE', e.age);
    if (e.cause != null) _line(2, 'CAUS', e.cause);
    _citations(2, e.citations);
    _notes(2, e.notes);
    _extra(2, e.gedcom);
  }

  static String? _dutchOrName(EventType t) =>
      t == EventType.other ? null : t.name;

  void _place(int level, String placeId) {
    final title = tree.placeTitle(placeId);
    if (title.isEmpty) return;
    _line(level, 'PLAC', title);
    final place = tree.get<Place>(placeId);
    if (place != null && place.hasCoordinates) {
      _line(level + 1, 'MAP');
      _line(level + 2, 'LATI', _coordinate(place.latitude!, 'N', 'S'));
      _line(level + 2, 'LONG', _coordinate(place.longitude!, 'E', 'W'));
    }
  }

  static String _coordinate(double v, String plus, String minus) {
    var text = v.abs().toStringAsFixed(6);
    text = text
        .replaceFirst(RegExp(r'0+$'), '')
        .replaceFirst(RegExp(r'\.$'), '');
    return '${v < 0 ? minus : plus}$text';
  }

  void _family(Family f) {
    _write(0, 'FAM', null, xref: _xref(f));
    final partners = f.partners
        .map(tree.get<Person>)
        .whereType<Person>()
        .where(_included)
        .toList();
    // HUSB and WIFE as GEDCOM 5.5.1 has them: by sex, or by order.
    Person? husband;
    Person? wife;
    for (final p in partners) {
      if (p.sex == Sex.female && wife == null) {
        wife = p;
      } else if (husband == null && p.sex != Sex.female) {
        husband = p;
      } else {
        wife ??= p;
      }
    }
    if (husband != null) _line(1, 'HUSB', _xref(husband));
    if (wife != null) _line(1, 'WIFE', _xref(wife));
    for (final c in f.children) {
      final child = tree.get<Person>(c.personId);
      if (child == null || !_included(child)) continue;
      _line(1, 'CHIL', _xref(child));
    }
    // A family of the living shows nothing but who is in it.
    final full = partners.every(_full);
    if (!full) return;
    for (final e in f.events) {
      _event(e, family: true);
    }
    _citations(1, f.citations);
    _notes(1, f.notes);
    _extra(1, f.origin?.extra);
  }

  void _citations(int level, List<String> ids) {
    for (final id in ids) {
      final c = tree.get<Citation>(id);
      if (c == null) continue;
      final source = tree.get<Source>(c.sourceId);
      if (source == null) continue;
      _cited.add(c.id);
      _line(level, 'SOUR', _xref(source));
      if (c.page != null) _line(level + 1, 'PAGE', c.page);
      if (c.date != null || c.transcription != null) {
        _line(level + 1, 'DATA');
        if (c.date != null) _line(level + 2, 'DATE', c.date!.gedcom551);
        if (c.transcription != null) _line(level + 2, 'TEXT', c.transcription);
      }
      final quay = switch (c.confidence) {
        Confidence.unreliable => '0',
        Confidence.questionable => '1',
        Confidence.secondary => '2',
        Confidence.primary => '3',
        Confidence.unknown => null,
      };
      if (quay != null) _line(level + 1, 'QUAY', quay);
      if (c.url != null && c.url != c.page) {
        _line(
          level + 1,
          'NOTE',
          c.accessed == null ? c.url : '${c.url} (bekeken ${c.accessed})',
        );
      }
      for (final m in c.mediaIds) {
        if (!tree.contains(m)) continue;
        _shownMedia.add(m);
        _line(level + 1, 'OBJE', _mediaXref(m));
      }
      _notes(level + 1, c.notes);
      _extra(level + 1, c.origin?.extra);
    }
  }

  void _source(Source s) {
    _write(0, 'SOUR', null, xref: _xref(s));
    _line(1, 'TITL', s.title);
    if (s.author != null) _line(1, 'AUTH', s.author);
    if (s.publication != null) _line(1, 'PUBL', s.publication);
    if (s.repositoryId != null && tree.contains(s.repositoryId!)) {
      _line(1, 'REPO', _xref(tree[s.repositoryId!]!));
      if (s.callNumber != null) _line(2, 'CALN', s.callNumber);
    }
    if (s.url != null) _line(1, 'NOTE', s.url);
    _notes(1, s.notes);
    _extra(1, s.origin?.extra);
  }

  void _repository(Repository r) {
    _write(0, 'REPO', null, xref: _xref(r));
    _line(1, 'NAME', r.name);
    if (r.address != null) _line(1, 'ADDR', r.address);
    if (r.url != null) _line(1, 'WWW', r.url);
    _notes(1, r.notes);
  }

  void _media(Media m) {
    _write(0, 'OBJE', null, xref: _xref(m));
    final path = mediaPath?.call(m) ?? m.originalPath ?? m.file?.path;
    _line(1, 'FILE', path ?? '');
    final form = (m.file?.extension ?? path?.split('.').last ?? '')
        .toLowerCase();
    if (form.isNotEmpty) _line(2, 'FORM', form == 'jpeg' ? 'jpg' : form);
    if (m.title != null) _line(2, 'TITL', m.title);
    if (m.date != null) _line(1, '_DATE', m.date!.gedcom551);
    if (m.description != null) _line(1, 'NOTE', m.description);
    _citations(1, m.citations);
    _notes(1, m.notes);
  }

  void _notes(int level, List<String> notes) {
    for (final n in notes) {
      _line(level, 'NOTE', n);
    }
  }

  /// Lines kept from an import, their levels counted from [level].
  void _extra(int level, List<String>? lines) {
    if (lines == null) return;
    for (final l in lines) {
      final m = RegExp(r'^(\d+)\s(.*)$').firstMatch(l);
      if (m == null) continue;
      final kept = int.parse(m.group(1)!) - 1 + level;
      final rest = m.group(2)!;
      // Pointers to records of the old file name nothing here.
      if (_pointer.hasMatch(rest)) continue;
      _out.write('$kept $rest\n');
    }
  }

  static final RegExp _pointer = RegExp(r'^[A-Z_0-9]+ @[^@]+@$');

  /// A line, its text broken over CONT and CONC lines as GEDCOM needs.
  void _line(int level, String tag, [String? value]) =>
      _write(level, tag, value);

  void _write(int level, String tag, String? value, {String? xref}) {
    final head = xref == null ? '$level $tag' : '$level $xref $tag';
    if (value == null || value.isEmpty) {
      _out.write('$head\n');
      return;
    }
    final lines = value.replaceAll('\r\n', '\n').split('\n');
    for (var i = 0; i < lines.length; i++) {
      var text = lines[i].replaceAll('@', '@@');
      // Pointers stay as they are.
      if (RegExp(r'^@@[A-Z]+\d*@@$').hasMatch(text)) text = lines[i];
      final prefix = i == 0 ? head : '${level + 1} CONT';
      // Lines of at most 248 characters of value.
      const width = 200;
      if (text.length <= width) {
        _out.write(text.isEmpty ? '$prefix\n' : '$prefix $text\n');
        continue;
      }
      var start = 0;
      var first = true;
      while (start < text.length) {
        var end = start + width < text.length ? start + width : text.length;
        // Not between a space and its word: CONC joins without a space,
        // and some programs trim the line's end.
        while (end < text.length &&
            end > start + 1 &&
            (text[end - 1] == ' ' || text[end] == ' ')) {
          end--;
        }
        final part = text.substring(start, end);
        _out.write(first ? '$prefix $part\n' : '${level + 1} CONC $part\n');
        first = false;
        start = end;
      }
    }
  }
}

/// People in the order an export lists them: by surname, given name, birth.
int comparePeopleForExport(Person a, Person b) => comparePeople(a, b);
