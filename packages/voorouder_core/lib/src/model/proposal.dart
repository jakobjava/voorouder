part of 'record.dart';

enum ProposalStatus { pending, accepted, rejected }

/// One record a [Proposal] would write.
@immutable
final class ProposedChange {
  const ProposedChange({
    required this.kind,
    required this.id,
    required this.base,
    required this.record,
  });

  factory ProposedChange.fromJson(JsonObject json) {
    final kindName = json.requireString('kind');
    return ProposedChange(
      kind:
          RecordKind.named(kindName) ??
          (throw FormatException('Unknown kind "$kindName"')),
      id: json.requireString('id'),
      base: json.string('base'),
      record: json.object('record')?.map,
    );
  }

  final RecordKind kind;
  final String id;

  /// The fingerprint of the record's file the change was made from, or
  /// null for a new record. If the file has changed since, the change is
  /// shown against what it is now before it can be accepted.
  final String? base;

  /// The record as it would be, as its file would hold it.
  final Map<String, Object?>? record;

  /// The record as it would be.
  Record? get proposed => record == null ? null : Record.fromJson(record);

  Map<String, Object?> toJson() => <String, Object?>{
    'kind': kind.name,
    'id': id,
    'base': base,
    'record': record,
  };
}

/// Changes an agent proposes, with the reasons and the citations for them,
/// waiting for the person to accept or reject them.
///
/// Agents do not change people, families or events themselves: they
/// propose, and nothing changes until the proposal is accepted.
final class Proposal extends Record {
  const Proposal({
    required super.id,
    required super.created,
    required super.changed,
    super.notes,
    super.origin,
    required this.summary,
    this.reasoning,
    this.status = ProposalStatus.pending,
    this.changes = const <ProposedChange>[],
    this.decided,
  });

  factory Proposal.fromJson(JsonObject json, CommonFields c) => Proposal(
    id: c.id,
    created: c.created,
    changed: c.changed,
    notes: c.notes,
    origin: c.origin,
    summary: json.requireString('summary'),
    reasoning: json.string('reasoning'),
    status: json.choice(
      'status',
      ProposalStatus.values,
      ProposalStatus.pending,
    ),
    changes: json.objects('changes').map(ProposedChange.fromJson).toList(),
    decided: json.object('decided') == null
        ? null
        : Stamp.fromJson(json.object('decided')!),
  );

  /// What it would do, in a line: "Doop van Jan Jansz toevoegen".
  final String summary;

  /// Why: how the evidence was read.
  final String? reasoning;

  final ProposalStatus status;
  final List<ProposedChange> changes;

  /// When it was accepted or rejected, and by whom.
  final Stamp? decided;

  @override
  RecordKind get kind => RecordKind.proposal;

  @override
  Map<String, Object?> body() {
    final m = <String, Object?>{'summary': summary};
    putIf(m, 'reasoning', reasoning);
    m['status'] = status.name;
    m['changes'] = [for (final c in changes) c.toJson()];
    if (decided != null) m['decided'] = decided!.toJson();
    return m;
  }

  Proposal decide(ProposalStatus status, Stamp stamp) => Proposal(
    id: id,
    created: created,
    changed: stamp,
    notes: notes,
    origin: origin,
    summary: summary,
    reasoning: reasoning,
    status: status,
    changes: changes,
    decided: stamp,
  );

  @override
  Proposal touched(Stamp stamp) => Proposal(
    id: id,
    created: created,
    changed: stamp,
    notes: notes,
    origin: origin,
    summary: summary,
    reasoning: reasoning,
    status: status,
    changes: changes,
    decided: decided,
  );
}
