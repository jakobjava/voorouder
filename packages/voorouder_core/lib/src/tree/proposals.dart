/// Proposals made, and proposals accepted: an agent's changes gathered as
/// records, and made again over the tree as it is when the person accepts
/// them.
library;

import 'dart:convert';

import '../model/record.dart';
import '../ulid.dart';
import 'family_tree.dart';

/// Gathers the records a proposal would write, each with the record as it
/// was ([ProposedChange.before]) and its file's fingerprint
/// ([ProposedChange.base]).
final class ProposalBuilder {
  ProposalBuilder(this.tree, {required this.fingerprint});

  final FamilyTree tree;

  /// The fingerprint of a record's file as it is now, or null.
  final String? Function(Record record) fingerprint;

  final Map<String, ProposedChange> _changes = <String, ProposedChange>{};

  /// Records written so far, by id: what the next change builds on.
  final Map<String, Record> _now = <String, Record>{};

  /// The record [id] as this proposal has it so far.
  T? current<T extends Record>(String id) {
    final r = _now[id] ?? tree[id];
    return r is T ? r : null;
  }

  /// A view of the tree with this proposal's records in it.
  FamilyTree get view => FamilyTree(<Record>[
    ...tree.records.where((r) => !_now.containsKey(r.id)),
    ..._now.values,
  ]);

  /// Adds [record] to the proposal, new or changed.
  void put(Record record) {
    final earlier = _changes[record.id];
    final original = tree[record.id];
    _changes[record.id] = ProposedChange(
      kind: record.kind,
      id: record.id,
      base: earlier?.base ?? (original == null ? null : fingerprint(original)),
      before: earlier?.before ?? original?.toJson(),
      record: record.toJson(),
    );
    _now[record.id] = record;
  }

  void putAll(Iterable<Record> records) => records.forEach(put);

  bool get isEmpty => _changes.isEmpty;

  List<ProposedChange> get changes => _changes.values.toList();

  /// The proposal, by [by], ready to be written.
  Proposal build({
    required String summary,
    required String by,
    String? reasoning,
  }) {
    final c = CommonFields.fresh(Ulid.generate(), by);
    return Proposal(
      id: c.id,
      created: c.created,
      changed: c.changed,
      summary: summary,
      reasoning: reasoning,
      changes: changes,
    );
  }
}

/// A change of a proposal, made ready to be written over the tree as it
/// is now.
final class ResolvedChange {
  const ResolvedChange(
    this.change,
    this.record, {
    this.stale = false,
    this.conflicts = const <String>[],
  });

  final ProposedChange change;

  /// What to write; null when the record is to be deleted, or when it was
  /// deleted from the tree since and there is nothing to change.
  final Record? record;

  /// The record changed since the proposal was made: the change was made
  /// again over what it is now.
  final bool stale;

  /// Fields both the proposal and the tree changed differently since: the
  /// tree's are kept.
  final List<String> conflicts;
}

/// Each change of [proposal] made ready to be written over [tree] as it is
/// now, [fingerprint] telling how a record's file is now.
///
/// A record unchanged since the proposal is written as proposed. One
/// changed since has the proposal's change made again over it
/// ([mergeRecords]), so that neither the person's change nor the agent's
/// is lost.
List<ResolvedChange> resolveProposal(
  FamilyTree tree,
  Proposal proposal, {
  required String? Function(Record record) fingerprint,
}) {
  final out = <ResolvedChange>[];
  for (final c in proposal.changes) {
    final now = tree[c.id];
    final proposed = c.record;
    if (c.base == null) {
      // A new record; made already, somehow, it is merged as a changed one.
      if (now == null) {
        out.add(
          ResolvedChange(
            c,
            proposed == null ? null : Record.fromJson(proposed),
          ),
        );
        continue;
      }
    }
    if (now == null) {
      // Deleted since: nothing to change.
      out.add(ResolvedChange(c, null, stale: true));
      continue;
    }
    if (c.base != null && fingerprint(now) == c.base) {
      out.add(
        ResolvedChange(c, proposed == null ? null : Record.fromJson(proposed)),
      );
      continue;
    }
    if (proposed == null) {
      out.add(ResolvedChange(c, null, stale: true));
      continue;
    }
    final (merged, conflicts) = mergeRecords(
      before: c.before ?? const <String, Object?>{},
      proposed: proposed,
      current: now.toJson(),
    );
    out.add(
      ResolvedChange(
        c,
        Record.fromJson(merged),
        stale: true,
        conflicts: conflicts,
      ),
    );
  }
  return out;
}

/// Three records' JSON made one: what [proposed] changed from [before],
/// made over [current].
///
/// A field the proposal left alone is as it is now; one only the proposal
/// changed is as proposed. A field both changed is merged when it is a
/// list — of things with ids (events, names), of children, or of text —
/// by what was added, changed and taken out of it; anything else both
/// changed differently stays as it is now, and is named among the
/// conflicts.
(Map<String, Object?>, List<String>) mergeRecords({
  required Map<String, Object?> before,
  required Map<String, Object?> proposed,
  required Map<String, Object?> current,
}) {
  final out = Map<String, Object?>.of(current);
  final conflicts = <String>[];
  final keys = <String>{...before.keys, ...proposed.keys};
  for (final key in keys) {
    if (key == 'created' || key == 'changed') continue;
    final b = before[key];
    final p = proposed[key];
    final c = current[key];
    if (_same(p, b)) continue; // the proposal left it alone
    if (_same(c, b) || _same(c, p)) {
      if (p == null) {
        out.remove(key);
      } else {
        out[key] = p;
      }
      continue;
    }
    final merged = _mergeLists(b, p, c);
    if (merged != null) {
      out[key] = merged;
    } else {
      conflicts.add(key);
    }
  }
  return (out, conflicts);
}

bool _same(Object? a, Object? b) => jsonEncode(a) == jsonEncode(b);

/// The key a list's item is known by: its id, the person a child link
/// names, or itself.
String _keyOf(Object? item) {
  if (item is Map) {
    final id = item['id'] ?? item['person'] ?? item['name'];
    if (id is String) return id;
  }
  return jsonEncode(item);
}

List<Object?>? _mergeLists(Object? before, Object? proposed, Object? current) {
  List<Object?> list(Object? v) => v is List ? v : const <Object?>[];
  if ((proposed != null && proposed is! List) ||
      (current != null && current is! List)) {
    return null;
  }
  final b = <String, Object?>{for (final x in list(before)) _keyOf(x): x};
  final p = <String, Object?>{for (final x in list(proposed)) _keyOf(x): x};
  final out = <Object?>[];
  final seen = <String>{};
  for (final x in list(current)) {
    final k = _keyOf(x);
    seen.add(k);
    if (b.containsKey(k) && !p.containsKey(k)) {
      // The proposal took it out: out, unless it changed since.
      if (_same(x, b[k])) continue;
      out.add(x);
    } else if (p.containsKey(k) &&
        b.containsKey(k) &&
        !_same(p[k], b[k]) &&
        _same(x, b[k])) {
      // The proposal changed it, and nobody else did.
      out.add(p[k]);
    } else {
      out.add(x);
    }
  }
  // What the proposal added.
  for (final MapEntry(key: k, value: x) in p.entries) {
    if (!b.containsKey(k) && !seen.contains(k)) out.add(x);
  }
  return out;
}
