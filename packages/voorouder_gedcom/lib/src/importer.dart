/// A GEDCOM file made into voorouder's records.
library;

import 'dart:typed_data';

import 'package:voorouder_core/voorouder_core.dart';

import 'decoding.dart';
import 'nodes.dart';
import 'places.dart';

/// What an import made, and what it could not.
final class GedcomImport {
  GedcomImport._(this.fileName, this.charset);

  /// The name of the file read.
  final String fileName;

  /// The character set it was read as.
  final String charset;

  /// The records made, people first, in the file's order.
  final List<Record> records = <Record>[];

  /// Media whose files the file names, by the [Media] record's id: paths
  /// as the file wrote them, for the store to copy in if it can find them.
  final Map<String, String> mediaPaths = <String, String>{};

  final List<GedcomWarning> warnings = <GedcomWarning>[];

  /// The tags read but not understood, kept in the records' [Origin.extra]
  /// or [Event.gedcom], with how often each came.
  final Map<String, int> keptTags = <String, int>{};

  /// How many records of each kind were made.
  Map<RecordKind, int> get counts {
    final out = <RecordKind, int>{};
    for (final r in records) {
      out[r.kind] = (out[r.kind] ?? 0) + 1;
    }
    return out;
  }

  /// Reads [bytes], the GEDCOM file named [fileName], into records stamped
  /// as made by its import at [at].
  static GedcomImport read(
    Uint8List bytes, {
    required String fileName,
    DateTime? at,
  }) {
    final (text, charset) = decodeGedcom(bytes);
    final import = GedcomImport._(fileName, charset);
    final (nodes, warnings) = parseGedcom(text);
    import.warnings.addAll(warnings);
    _Importer(
      import,
      nodes,
      Stamp((at ?? DateTime.now()).toUtc(), Author.import(fileName)),
    ).run();
    return import;
  }
}

/// Event tags, as GEDCOM 5.5.1 and 7 name them.
const Map<String, EventType> _eventTags = <String, EventType>{
  'BIRT': EventType.birth,
  'CHR': EventType.baptism,
  'BAPM': EventType.baptism,
  'DEAT': EventType.death,
  'BURI': EventType.burial,
  'CREM': EventType.cremation,
  'MARR': EventType.marriage,
  'MARB': EventType.banns,
  'ENGA': EventType.engagement,
  'MARC': EventType.marriageContract,
  'MARS': EventType.marriageContract,
  'MARL': EventType.banns,
  'DIV': EventType.divorce,
  'DIVF': EventType.divorce,
  'ANUL': EventType.annulment,
  'RESI': EventType.residence,
  'OCCU': EventType.occupation,
  'EDUC': EventType.education,
  'RELI': EventType.religion,
  'EMIG': EventType.emigration,
  'IMMI': EventType.immigration,
  'NATU': EventType.naturalisation,
  'CENS': EventType.census,
  'PROB': EventType.probate,
  'WILL': EventType.will,
  '_MILT': EventType.military,
  '_MIL': EventType.military,
  'CONF': EventType.confirmation,
  'FCOM': EventType.firstCommunion,
  'GRAD': EventType.graduation,
  'RETI': EventType.retirement,
  'TITL': EventType.title,
  'PROP': EventType.property,
  'DSCR': EventType.description,
  'NATI': EventType.nationality,
  'EVEN': EventType.other,
  'FACT': EventType.other,
  'ADOP': EventType.other,
  'BLES': EventType.other,
  'BARM': EventType.other,
  'BASM': EventType.other,
  'CHRA': EventType.other,
  'ORDN': EventType.other,
  'SSN': EventType.other,
  'IDNO': EventType.other,
  'NCHI': EventType.other,
  'NMR': EventType.other,
  'CAST': EventType.other,
};

/// What [EventType.other] events from these tags are called.
const Map<String, String> _otherLabels = <String, String>{
  'ADOP': 'adoptie',
  'BLES': 'zegening',
  'BARM': 'bar mitswa',
  'BASM': 'bat mitswa',
  'CHRA': 'volwassenendoop',
  'ORDN': 'wijding',
  'SSN': 'sofinummer',
  'IDNO': 'identificatienummer',
  'NCHI': 'aantal kinderen',
  'NMR': 'aantal huwelijken',
  'CAST': 'kaste',
};

/// Tags read in every record, not kept as extra.
const Set<String> _ignored = <String>{'CHAN', 'FAMS', 'CREA'};

final class _Importer {
  _Importer(this.out, this.nodes, this.stamp);

  final GedcomImport out;
  final List<GedcomNode> nodes;
  final Stamp stamp;

  /// Every record's new id, by its cross-reference.
  final Map<String, String> _ids = <String, String>{};
  final Map<String, GedcomNode> _byXref = <String, GedcomNode>{};

  /// How a child belongs to a family, from the child's `FAMC … PEDI`, by
  /// child and family cross-reference.
  final Map<(String, String), ChildRelation> _pedigree =
      <(String, String), ChildRelation>{};

  /// Citations made, by what they say, so one cited twice is made once.
  final Map<String, String> _citations = <String, String>{};

  /// Sources made for citations written out in a fact, by their text.
  final Map<String, String> _inlineSources = <String, String>{};

  late final PlaceBuilder _places = PlaceBuilder(
    stamp: stamp,
    file: out.fileName,
    newId: Ulid.generate,
  );

  void run() {
    for (final n in nodes) {
      if (n.xref != null) {
        if (_byXref.containsKey(n.xref)) {
          out.warnings.add(
            GedcomWarning(n.line, '${n.xref} komt twee keer voor'),
          );
          continue;
        }
        _byXref[n.xref!] = n;
        if (n.tag != 'NOTE' && n.tag != 'SUBM' && n.tag != 'SNOTE') {
          _ids[n.xref!] = Ulid.generate();
        }
      }
    }
    final head = nodes.where((n) => n.tag == 'HEAD').firstOrNull;
    _places.jurisdictions = head?.child('PLAC')?.text('FORM');

    // Pedigrees first: families need them.
    for (final n in nodes.where((n) => n.tag == 'INDI')) {
      for (final famc in n.all('FAMC')) {
        final fam = famc.pointer;
        if (fam == null) continue;
        _pedigree[(n.xref!, fam)] = _relation(famc.text('PEDI'));
      }
    }

    final people = <Record>[];
    final families = <Record>[];
    final rest = <Record>[];
    for (final n in nodes) {
      switch (n.tag) {
        case 'INDI':
          people.add(_person(n));
        case 'FAM':
          families.add(_family(n));
        case 'SOUR':
          rest.add(_source(n));
        case 'REPO':
          rest.add(_repository(n));
        case 'OBJE':
          rest.add(_media(n));
        case 'HEAD' || 'TRLR' || 'SUBM' || 'SUBN' || 'NOTE' || 'SNOTE':
          break;
        default:
          _keep(n.tag);
          out.warnings.add(
            GedcomWarning(n.line, 'record ${n.tag} niet ingelezen'),
          );
      }
    }
    out.records
      ..addAll(people)
      ..addAll(families)
      ..addAll(_places.places)
      ..addAll(rest.map(_withPeople))
      ..addAll(_extra.map(_withPeople));
  }

  /// Citations, sources and media made along the way.
  final List<Record> _extra = <Record>[];

  void _keep(String tag) => out.keptTags[tag] = (out.keptTags[tag] ?? 0) + 1;

  Origin _origin(GedcomNode n, List<String> extra) =>
      Origin(file: out.fileName, xref: n.xref, extra: extra);

  String? _id(String? pointer, int line) {
    if (pointer == null) return null;
    final id = _ids[pointer];
    if (id == null) {
      out.warnings.add(GedcomWarning(line, '$pointer bestaat niet'));
    }
    return id;
  }

  // --------------------------------------------------------------- people

  Person _person(GedcomNode n) {
    final names = <PersonName>[];
    final events = <Event>[];
    final citations = <String>[];
    final notes = <String>[];
    final extra = <String>[];
    var sex = Sex.unknown;
    var private = false;
    String? portrait;

    for (final c in n.children) {
      final type = _eventTags[c.tag];
      if (type != null) {
        events.add(_event(c, type, owner: _ids[n.xref]));
        continue;
      }
      switch (c.tag) {
        case 'NAME':
          names.add(_name(c));
        case 'SEX':
          sex = switch (c.value.trim().toUpperCase()) {
            'M' => Sex.male,
            'F' => Sex.female,
            _ => Sex.unknown,
          };
        case 'SOUR':
          citations.addAll(_cite(c));
        case 'NOTE' || 'SNOTE':
          notes.addAll(_note(c));
        case 'OBJE':
          final m = _mediaRef(c);
          if (m != null) {
            portrait ??= m;
            _show(m, _ids[n.xref]!);
          }
        case 'RESN':
          private = true;
        case 'FAMC':
          // Read above, and in the family.
          for (final g in c.children.where((g) => g.tag != 'PEDI')) {
            _keep('FAMC.${g.tag}');
            extra.addAll(g.toLines(1));
          }
        default:
          if (_ignored.contains(c.tag)) continue;
          _keep(c.tag);
          extra.addAll(c.toLines(1));
      }
    }
    return Person(
      id: _ids[n.xref]!,
      created: stamp,
      changed: stamp,
      origin: _origin(n, extra),
      names: names,
      sex: sex,
      events: events,
      private: private,
      portraitId: portrait,
      citations: citations,
      notes: notes,
    );
  }

  PersonName _name(GedcomNode n) {
    // "Jan /van der Berg/ jr."
    final raw = n.value.trim();
    final slash = RegExp(r'^([^/]*)/([^/]*)/?(.*)$').firstMatch(raw);
    var given = (slash?.group(1) ?? raw).trim();
    var surname = (slash?.group(2) ?? '').trim();
    var suffix = (slash?.group(3) ?? '').trim();
    var prefix = '';
    given = n.text('GIVN') ?? given;
    suffix = n.text('NSFX') ?? suffix;
    final spfx = n.text('SPFX');
    final surn = n.text('SURN');
    if (spfx != null) {
      prefix = spfx;
      surname = surn ?? _withoutPrefix(surname, spfx);
    } else if (surn != null) {
      surname = surn;
      final split = splitSurnamePrefix(surname);
      prefix = split.$1;
      surname = split.$2;
    } else {
      final split = splitSurnamePrefix(surname);
      prefix = split.$1;
      surname = split.$2;
    }
    final type = switch (n.text('TYPE')?.toLowerCase()) {
      'birth' || null => NameType.birth,
      'married' => NameType.married,
      'aka' || 'also known as' || 'immigrant' => NameType.alias,
      'religious' => NameType.religious,
      'adopted' => NameType.adopted,
      _ => NameType.unknown,
    };
    return PersonName(
      id: Ulid.generate(),
      type: type,
      given: given,
      prefix: prefix,
      surname: surname == '_' ? '' : surname,
      suffix: suffix,
      title: n.text('NPFX') ?? '',
      nickname: n.text('NICK') ?? '',
      citations: [for (final s in n.all('SOUR')) ..._cite(s)],
    );
  }

  String _withoutPrefix(String surname, String prefix) {
    final lower = surname.toLowerCase();
    final p = prefix.toLowerCase();
    if (lower.startsWith('$p ')) return surname.substring(p.length + 1).trim();
    return surname;
  }

  /// An event; its media are shown as of [owner], a person.
  Event _event(GedcomNode n, EventType type, {String? owner}) {
    final extra = <String>[];
    final citations = <String>[];
    final notes = <String>[];
    String? placeId;
    GenDate? date;
    String? label = _otherLabels[n.tag];
    String? age;
    String? cause;
    for (final c in n.children) {
      switch (c.tag) {
        case 'DATE':
          date = GenDate.parse(c.value);
          final phrase = c.text('PHRASE');
          if (phrase != null && date != null && date.phrase == null) {
            date = GenDate.parse('${date.gedcom} ($phrase)');
          }
        case 'PLAC':
          placeId = _places.place(c);
        case 'TYPE':
          // A finer kind of the event, or what an EVEN or FACT was.
          label = c.value.trim().isEmpty ? label : c.value.trim();
        case 'AGE':
          age = c.value.trim();
        case 'CAUS':
          cause = c.value.trim();
        case 'SOUR':
          citations.addAll(_cite(c));
        case 'NOTE' || 'SNOTE':
          notes.addAll(_note(c));
        case 'OBJE' when owner != null:
          final m = _mediaRef(c);
          if (m != null) _show(m, owner);
        default:
          _keep('${n.tag}.${c.tag}');
          extra.addAll(c.toLines(1));
      }
    }
    // "1 DEAT Y" says only that it happened; "1 OCCU smid" says what.
    var value = n.value.trim();
    if (value.toUpperCase() == 'Y') value = '';
    return Event(
      id: Ulid.generate(),
      type: type,
      label: label,
      date: date,
      placeId: placeId,
      value: value.isEmpty ? null : value,
      age: age,
      cause: cause,
      citations: citations,
      notes: notes,
      gedcom: extra,
    );
  }

  static ChildRelation _relation(String? pedi) => switch (pedi?.toLowerCase()) {
    'birth' || null => ChildRelation.birth,
    'adopted' => ChildRelation.adopted,
    'foster' => ChildRelation.foster,
    'step' => ChildRelation.step,
    'sealing' => ChildRelation.unknown,
    _ => ChildRelation.unknown,
  };

  // ------------------------------------------------------------- families

  Family _family(GedcomNode n) {
    final partners = <String>[];
    final children = <ChildLink>[];
    final events = <Event>[];
    final citations = <String>[];
    final notes = <String>[];
    final extra = <String>[];
    for (final c in n.children) {
      final type = _eventTags[c.tag];
      if (type != null && c.tag != 'TITL') {
        events.add(_event(c, type));
        continue;
      }
      switch (c.tag) {
        case 'HUSB' || 'WIFE':
          final id = _id(c.pointer, c.line);
          if (id != null && !partners.contains(id)) partners.add(id);
        case 'CHIL':
          final id = _id(c.pointer, c.line);
          if (id == null) continue;
          var relation =
              _pedigree[(c.pointer!, n.xref!)] ?? ChildRelation.birth;
          // Family Tree Maker and others say it on the child's line.
          final frel = c.text('_FREL') ?? c.text('_MREL');
          if (frel != null && relation == ChildRelation.birth) {
            relation = _relation(frel == 'Natural' ? 'birth' : frel);
          }
          children.add(ChildLink(id, relation: relation));
        case 'SOUR':
          citations.addAll(_cite(c));
        case 'NOTE' || 'SNOTE':
          notes.addAll(_note(c));
        default:
          if (_ignored.contains(c.tag)) continue;
          _keep(c.tag);
          extra.addAll(c.toLines(1));
      }
    }
    final married = events.any(
      (e) => e.type == EventType.marriage || e.type == EventType.divorce,
    );
    return Family(
      id: _ids[n.xref]!,
      created: stamp,
      changed: stamp,
      origin: _origin(n, extra),
      partners: partners,
      type: married ? FamilyType.married : FamilyType.unknown,
      children: children,
      events: events,
      citations: citations,
      notes: notes,
    );
  }

  // -------------------------------------------------------------- sources

  Source _source(GedcomNode n) {
    final notes = <String>[];
    final extra = <String>[];
    String? repository;
    String? callNumber;
    for (final c in n.children) {
      switch (c.tag) {
        case 'REPO':
          repository = _id(c.pointer, c.line);
          callNumber = c.text('CALN');
        case 'TEXT':
          notes.add(c.value.trim());
        case 'NOTE' || 'SNOTE':
          notes.addAll(_note(c));
        case 'TITL' || 'AUTH' || 'PUBL' || 'ABBR' || 'WWW':
          break;
        default:
          if (_ignored.contains(c.tag)) continue;
          _keep('SOUR.${c.tag}');
          extra.addAll(c.toLines(1));
      }
    }
    final title = n.text('TITL') ?? n.text('ABBR') ?? n.xref!;
    return Source(
      id: _ids[n.xref]!,
      created: stamp,
      changed: stamp,
      origin: _origin(n, extra),
      title: title,
      type: guessSourceType(title),
      author: n.text('AUTH'),
      publication: n.text('PUBL'),
      repositoryId: repository,
      callNumber: callNumber,
      url: n.text('WWW'),
      notes: notes.where((t) => t.isNotEmpty).toList(),
    );
  }

  Repository _repository(GedcomNode n) {
    final address = n.child('ADDR');
    final addressText = address == null
        ? null
        : <String>{
            if (address.value.trim().isNotEmpty) address.value.trim(),
            for (final tag in const <String>[
              'ADR1',
              'ADR2',
              'CITY',
              'POST',
              'CTRY',
            ])
              ?address.text(tag),
          }.join('\n');
    final name = n.text('NAME') ?? n.xref!;
    return Repository(
      id: _ids[n.xref]!,
      created: stamp,
      changed: stamp,
      origin: _origin(n, const <String>[]),
      name: name,
      type: _guessRepositoryType(name, n.text('WWW')),
      address: addressText,
      url: n.text('WWW'),
      notes: [for (final c in n.all('NOTE')) ..._note(c)],
    );
  }

  /// Citations of a `SOUR` line under a fact: of a source record, or of a
  /// source written out in place.
  List<String> _cite(GedcomNode n) {
    String? sourceId;
    final pointer = n.pointer;
    if (pointer != null) {
      sourceId = _id(pointer, n.line);
      if (sourceId == null) return const <String>[];
    } else {
      final text = n.value.trim();
      if (text.isEmpty) return const <String>[];
      sourceId = _inlineSources[text];
      if (sourceId == null) {
        sourceId = Ulid.generate();
        _inlineSources[text] = sourceId;
        final firstLine = text.split('\n').first;
        _extra.add(
          Source(
            id: sourceId,
            created: stamp,
            changed: stamp,
            origin: Origin(file: out.fileName),
            title: firstLine.length > 120
                ? '${firstLine.substring(0, 117)}…'
                : firstLine,
            type: guessSourceType(firstLine),
            notes: text == firstLine ? const <String>[] : <String>[text],
          ),
        );
      }
    }
    final data = n.child('DATA');
    final page = n.text('PAGE');
    final dateText = data?.text('DATE');
    final transcription = data
        ?.all('TEXT')
        .map((t) => t.value.trim())
        .join('\n\n');
    final quay = n.text('QUAY');
    final notes = [for (final c in n.all('NOTE')) ..._note(c)];
    final media = <String>[for (final o in n.all('OBJE')) ?_mediaRef(o)];
    final url =
        n.text('WWW') ??
        (page != null && page.startsWith('http') ? page : null);

    final key = <Object?>[
      sourceId,
      page,
      dateText,
      transcription,
      quay,
      notes.join('|'),
      media.join('|'),
    ].join('\u0000');
    final known = _citations[key];
    if (known != null) return <String>[known];

    final id = Ulid.generate();
    _citations[key] = id;
    final extra = <String>[
      for (final c in n.children)
        if (!const <String>{
          'PAGE',
          'DATA',
          'QUAY',
          'NOTE',
          'OBJE',
          'WWW',
        }.contains(c.tag))
          ...c.toLines(1),
    ];
    _extra.add(
      Citation(
        id: id,
        created: stamp,
        changed: stamp,
        origin: extra.isEmpty ? null : Origin(file: out.fileName, extra: extra),
        sourceId: sourceId,
        page: page,
        date: dateText == null ? null : GenDate.parse(dateText),
        url: url,
        transcription: transcription == null || transcription.isEmpty
            ? null
            : transcription,
        mediaIds: media,
        confidence: switch (quay) {
          '0' => Confidence.unreliable,
          '1' => Confidence.questionable,
          '2' => Confidence.secondary,
          '3' => Confidence.primary,
          _ => Confidence.unknown,
        },
        notes: notes,
      ),
    );
    return <String>[id];
  }

  // ---------------------------------------------------------------- notes

  /// The words of a `NOTE`: written out, or the shared note it points to.
  List<String> _note(GedcomNode n) {
    final pointer = n.pointer;
    if (pointer != null) {
      final shared = _byXref[pointer];
      if (shared == null) {
        out.warnings.add(GedcomWarning(n.line, '$pointer bestaat niet'));
        return const <String>[];
      }
      final text = shared.value.trim();
      return text.isEmpty ? const <String>[] : <String>[text];
    }
    final text = n.value.trim();
    return text.isEmpty ? const <String>[] : <String>[text];
  }

  // ---------------------------------------------------------------- media

  /// The media an `OBJE` line under a fact or person names: a record it
  /// points to, or one written out in place, made into a record.
  String? _mediaRef(GedcomNode n) {
    final pointer = n.pointer;
    if (pointer != null) return _id(pointer, n.line);
    final media = _mediaFrom(n, Ulid.generate());
    if (media == null) return null;
    _extra.add(media);
    return media.id;
  }

  /// The people each media shows, by the media's id.
  final Map<String, List<String>> _shown = <String, List<String>>{};

  /// Notes that [mediaId] shows, or is about, [personId]: the whole
  /// picture, until the person marks where in it they are.
  void _show(String mediaId, String personId) {
    final people = _shown[mediaId] ??= <String>[];
    if (!people.contains(personId)) people.add(personId);
  }

  Record _withPeople(Record r) {
    final people = _shown[r.id];
    if (r is! Media || people == null) return r;
    return r.copyWith(
      regions: <MediaRegion>[
        ...r.regions,
        for (final p in people) MediaRegion(p, 0, 0, 1, 1),
      ],
    );
  }

  Media _media(GedcomNode n) =>
      _mediaFrom(n, _ids[n.xref]!) ??
      Media(
        id: _ids[n.xref]!,
        created: stamp,
        changed: stamp,
        origin: _origin(n, n.children.expand((c) => c.toLines(1)).toList()),
      );

  Media? _mediaFrom(GedcomNode n, String id) {
    final file = n.child('FILE');
    final path = file?.value.trim();
    if (path == null || path.isEmpty) return null;
    // GEDCOM 5.5.1 puts the title under FILE, 5.5 beside it.
    final title = file?.text('TITL') ?? n.text('TITL');
    out.mediaPaths[id] = path;
    return Media(
      id: id,
      created: stamp,
      changed: stamp,
      origin: Origin(file: out.fileName, xref: n.xref),
      originalPath: path,
      title: title,
      date: GenDate.parse(n.text('DATE') ?? ''),
      notes: [for (final c in n.all('NOTE')) ..._note(c)],
      citations: [for (final s in n.all('SOUR')) ..._cite(s)],
    );
  }
}

/// The surname prefixes (tussenvoegsels) of Dutch, German, French and
/// Italian names, longest first.
const List<String> surnamePrefixes = <String>[
  "van de l'", 'van der', 'van den', 'van de', "van 't", 'van het', //
  'in het', "in 't", 'in de', 'in den', 'op de', 'op den', "op 't",
  'uit de', 'uit den', "uit 't", 'aan de', 'aan den', 'bij de',
  'von der', 'von dem', 'von und zu', 'van', 'von', 'de', 'den', 'der',
  'des', 'het', "'t", 'te', 'ten', 'ter', 'zu', 'zum', 'zur', 'vom',
  'la', 'le', 'du', 'da', 'di', 'dos', 'del', 'della', "d'", 'l\'',
];

/// [surname] split into its prefix and the name itself: "van der Berg" is
/// ("van der", "Berg"). A name that is only a prefix stays a name.
(String, String) splitSurnamePrefix(String surname) {
  final trimmed = surname.trim();
  final lower = trimmed.toLowerCase();
  for (final p in surnamePrefixes) {
    final apostrophe = p.endsWith("'");
    final withSpace = apostrophe ? p : '$p ';
    if (lower.startsWith(withSpace) && lower.length > withSpace.length) {
      return (
        trimmed.substring(0, p.length),
        trimmed.substring(withSpace.length).trim(),
      );
    }
  }
  return ('', trimmed);
}

/// What kind of source a title names, from the words Dutch and German
/// archives use.
SourceType guessSourceType(String title) {
  final t = foldForSearch(title);
  bool has(List<String> words) => words.any(t.contains);
  if (has(<String>[
    'burgerlijke stand',
    'geboorteakte',
    'huwelijksakte',
    'overlijdensakte',
    'bs geboorte',
    'bs huwelijk',
    'bs overlijden',
    'standesamt',
    'civil regist',
  ])) {
    return SourceType.civil;
  }
  if (has(<String>[
    'dtb',
    'doopboek',
    'trouwboek',
    'begraafboek',
    'kerk',
    'parochie',
    'kirchenbuch',
    'taufen',
    'parish',
    'church',
  ])) {
    return SourceType.church;
  }
  if (has(<String>[
    'bevolkingsregister',
    'volkstelling',
    'gezinskaart',
    'persoonskaart',
    'persoonslijst',
    'census',
  ])) {
    return SourceType.population;
  }
  if (has(<String>['notari', 'notaris'])) return SourceType.notarial;
  if (has(<String>['militie', 'militair', 'stamboek', 'military'])) {
    return SourceType.military;
  }
  if (has(<String>['krant', 'courant', 'newspaper', 'zeitung', 'delpher'])) {
    return SourceType.newspaper;
  }
  if (has(<String>['graf', 'begraafplaats', 'grave', 'cemetery'])) {
    return SourceType.gravestone;
  }
  if (has(<String>['http', 'www.', '.nl', '.com', '.org'])) {
    return SourceType.website;
  }
  return SourceType.other;
}

RepositoryType _guessRepositoryType(String name, String? url) {
  final t = foldForSearch(name);
  if (t.contains('archief') || t.contains('archiv') || t.contains('archive')) {
    return RepositoryType.archive;
  }
  if (t.contains('bibliothe') || t.contains('library')) {
    return RepositoryType.library;
  }
  if (t.contains('kerk') || t.contains('parochie') || t.contains('church')) {
    return RepositoryType.church;
  }
  if (t.contains('museum')) return RepositoryType.museum;
  if (url != null || t.contains('.nl') || t.contains('.com')) {
    return RepositoryType.website;
  }
  return RepositoryType.other;
}
