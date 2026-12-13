/// The app's Dutch words for what the files name in English (ADR 7).
library;

import 'package:voorouder_core/voorouder_core.dart';

String eventLabel(EventType t) => switch (t) {
  EventType.birth => 'Geboorte',
  EventType.baptism => 'Doop',
  EventType.death => 'Overlijden',
  EventType.burial => 'Begrafenis',
  EventType.cremation => 'Crematie',
  EventType.marriage => 'Huwelijk',
  EventType.banns => 'Ondertrouw',
  EventType.engagement => 'Verloving',
  EventType.marriageContract => 'Huwelijkse voorwaarden',
  EventType.divorce => 'Echtscheiding',
  EventType.annulment => 'Nietigverklaring',
  EventType.residence => 'Woonplaats',
  EventType.occupation => 'Beroep',
  EventType.education => 'Opleiding',
  EventType.religion => 'Religie',
  EventType.emigration => 'Emigratie',
  EventType.immigration => 'Immigratie',
  EventType.naturalisation => 'Naturalisatie',
  EventType.census => 'Volkstelling',
  EventType.probate => 'Nalatenschap',
  EventType.will => 'Testament',
  EventType.military => 'Militaire dienst',
  EventType.confirmation => 'Belijdenis',
  EventType.firstCommunion => 'Eerste communie',
  EventType.graduation => 'Diploma',
  EventType.retirement => 'Pensioen',
  EventType.title => 'Titel',
  EventType.property => 'Bezit',
  EventType.description => 'Beschrijving',
  EventType.nationality => 'Nationaliteit',
  EventType.other => 'Overig',
};

/// What an event's [Event.value] is called, for the types that have one.
String? eventValueLabel(EventType t) => switch (t) {
  EventType.occupation => 'Beroep',
  EventType.religion => 'Religie',
  EventType.title => 'Titel',
  EventType.education => 'Opleiding',
  EventType.description => 'Beschrijving',
  EventType.nationality => 'Nationaliteit',
  EventType.property => 'Bezit',
  EventType.residence => 'Adres',
  EventType.military => 'Onderdeel',
  _ => null,
};

/// An event's name as shown: its own label for [EventType.other].
String eventTitle(Event e) {
  if (e.type == EventType.other && (e.label ?? '').isNotEmpty) {
    final l = e.label!;
    return l[0].toUpperCase() + l.substring(1);
  }
  return eventLabel(e.type);
}

/// The event types a person has, in the order a form offers them.
const List<EventType> personEventTypes = <EventType>[
  EventType.birth, EventType.baptism, EventType.death, EventType.burial, //
  EventType.cremation, EventType.residence, EventType.occupation,
  EventType.religion, EventType.confirmation, EventType.firstCommunion,
  EventType.education, EventType.graduation, EventType.military,
  EventType.census, EventType.emigration, EventType.immigration,
  EventType.naturalisation, EventType.nationality, EventType.title,
  EventType.property, EventType.will, EventType.probate,
  EventType.retirement, EventType.description, EventType.other,
];

/// The event types a family has.
const List<EventType> familyEventTypes = <EventType>[
  EventType.banns, EventType.marriage, EventType.engagement, //
  EventType.marriageContract, EventType.divorce, EventType.annulment,
  EventType.residence, EventType.census, EventType.other,
];

String sexLabel(Sex s) => switch (s) {
  Sex.male => 'Man',
  Sex.female => 'Vrouw',
  Sex.unknown => 'Onbekend',
};

String nameTypeLabel(NameType t) => switch (t) {
  NameType.birth => 'Geboortenaam',
  NameType.married => 'Naam na huwelijk',
  NameType.alias => 'Ook bekend als',
  NameType.religious => 'Kloosternaam',
  NameType.adopted => 'Adoptienaam',
  NameType.unknown => 'Andere naam',
};

String familyTypeLabel(FamilyType t) => switch (t) {
  FamilyType.married => 'Gehuwd',
  FamilyType.civilUnion => 'Geregistreerd partnerschap',
  FamilyType.unmarried => 'Ongehuwd',
  FamilyType.unknown => 'Onbekend',
};

String childRelationLabel(ChildRelation r) => switch (r) {
  ChildRelation.birth => 'Eigen kind',
  ChildRelation.adopted => 'Geadopteerd',
  ChildRelation.foster => 'Pleegkind',
  ChildRelation.step => 'Stiefkind',
  ChildRelation.guardian => 'Onder voogdij',
  ChildRelation.unknown => 'Onbekend',
};

String placeTypeLabel(PlaceType t) => switch (t) {
  PlaceType.country => 'Land',
  PlaceType.province => 'Provincie',
  PlaceType.region => 'Regio',
  PlaceType.municipality => 'Gemeente',
  PlaceType.city => 'Plaats',
  PlaceType.village => 'Dorp',
  PlaceType.hamlet => 'Buurtschap',
  PlaceType.parish => 'Parochie',
  PlaceType.street => 'Straat',
  PlaceType.address => 'Adres',
  PlaceType.building => 'Gebouw',
  PlaceType.farm => 'Boerderij',
  PlaceType.church => 'Kerk',
  PlaceType.cemetery => 'Begraafplaats',
  PlaceType.unknown => 'Onbekend',
};

String sourceTypeLabel(SourceType t) => switch (t) {
  SourceType.civil => 'Burgerlijke stand',
  SourceType.church => 'Kerkelijke registers (DTB)',
  SourceType.population => 'Bevolkingsregister',
  SourceType.notarial => 'Notarieel archief',
  SourceType.court => 'Rechterlijk archief',
  SourceType.military => 'Militaire registers',
  SourceType.tax => 'Belastingregisters',
  SourceType.land => 'Kadaster en onroerend goed',
  SourceType.newspaper => 'Krant',
  SourceType.book => 'Boek',
  SourceType.website => 'Website',
  SourceType.database => 'Index of database',
  SourceType.photo => 'Foto',
  SourceType.gravestone => 'Grafsteen',
  SourceType.oral => 'Mondelinge overlevering',
  SourceType.personal => 'Persoonlijk archief',
  SourceType.other => 'Overig',
};

String repositoryTypeLabel(RepositoryType t) => switch (t) {
  RepositoryType.archive => 'Archief',
  RepositoryType.library => 'Bibliotheek',
  RepositoryType.church => 'Kerk',
  RepositoryType.museum => 'Museum',
  RepositoryType.website => 'Website',
  RepositoryType.private => 'Particulier',
  RepositoryType.other => 'Overig',
};

String confidenceLabel(Confidence c) => switch (c) {
  Confidence.unknown => 'Niet beoordeeld',
  Confidence.unreliable => 'Onbetrouwbaar',
  Confidence.questionable => 'Twijfelachtig',
  Confidence.secondary => 'Secundair (later opgetekend)',
  Confidence.primary => 'Primair (uit die tijd)',
};

String livingReasonLabel(LivingReason r) => switch (r) {
  LivingReason.said => 'zo ingesteld',
  LivingReason.died => 'overlijden bekend',
  LivingReason.born => 'naar geboortejaar',
  LivingReason.estimated => 'geschat uit familie',
  LivingReason.unknown => 'geen gegevens',
};

/// A person's name for lists and charts: "Jan van der Berg", or
/// "(naamloos)".
String displayName(Person? p) {
  if (p == null) return 'Onbekend';
  final n = p.name.full;
  return n.isEmpty ? '(naamloos)' : n;
}

/// The years of a life: "1725–1790", "ca. 1725–1790", "1880–", "✝ 1790".
String lifeSpan(Person p) {
  String? year(Event? e) {
    final d = e?.date;
    if (d == null || !d.isPlaced) return null;
    final y = d.year!;
    return switch (d.kind) {
      DateKind.exact => '$y',
      DateKind.before => '<$y',
      DateKind.after => '>$y',
      _ => '~$y',
    };
  }

  final born = year(p.birthOrBaptism);
  final died = year(p.deathOrBurial);
  final dead = p.events.any((e) => e.type.meansDeath);
  if (born == null && died == null) return dead ? '✝' : '';
  if (died == null) return dead ? '$born–✝' : '$born–';
  if (born == null) return '✝ $died';
  return '$born–$died';
}

/// A date and place, shown together: "10 februari 2009, Velp".
String whenAndWhere(FamilyTree tree, Event e, {bool fullPlace = false}) {
  final parts = <String>[
    if (e.date != null) e.date!.dutch,
    if (e.placeId != null)
      fullPlace
          ? tree.placeTitle(e.placeId)
          : (tree.get<Place>(e.placeId)?.name ?? ''),
  ].where((s) => s.isNotEmpty);
  return parts.join(', ');
}

/// "1 bron", "3 bronnen".
String countSources(int n) => n == 1 ? '1 bron' : '$n bronnen';
