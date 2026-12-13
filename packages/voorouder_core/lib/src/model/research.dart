part of 'record.dart';

/// What a search turned up.
enum ResearchResult { found, partlyFound, notFound, inconclusive }

/// A search, written down: what was looked for, where, and what was found
/// — or that nothing was, so nobody looks there again in vain.
final class ResearchEntry extends Record {
  const ResearchEntry({
    required super.id,
    required super.created,
    required super.changed,
    super.notes,
    super.origin,
    required this.question,
    this.personIds = const <String>[],
    this.searched,
    this.repositoryId,
    this.sourceId,
    this.url,
    this.result = ResearchResult.inconclusive,
    this.citations = const <String>[],
    this.taskId,
  });

  factory ResearchEntry.fromJson(JsonObject json, CommonFields c) =>
      ResearchEntry(
        id: c.id,
        created: c.created,
        changed: c.changed,
        notes: c.notes,
        origin: c.origin,
        question: json.requireString('question'),
        personIds: json.strings('people'),
        searched: json.string('searched'),
        repositoryId: json.string('repository'),
        sourceId: json.string('source'),
        url: json.string('url'),
        result: json.choice(
          'result',
          ResearchResult.values,
          ResearchResult.inconclusive,
        ),
        citations: json.strings('citations'),
        taskId: json.string('task'),
      );

  /// What was looked for: "Doop van Jan Jansz, ca. 1725".
  final String question;

  /// Whom it was about.
  final List<String> personIds;

  /// How it was looked for: the index, the search terms, the years.
  final String? searched;

  final String? repositoryId;
  final String? sourceId;
  final String? url;
  final ResearchResult result;

  /// The citations made of what was found.
  final List<String> citations;

  /// The [Task] this was done for.
  final String? taskId;

  @override
  RecordKind get kind => RecordKind.research;

  @override
  Map<String, Object?> body() {
    final m = <String, Object?>{'question': question};
    putIf(m, 'people', personIds);
    putIf(m, 'searched', searched);
    putIf(m, 'repository', repositoryId);
    putIf(m, 'source', sourceId);
    putIf(m, 'url', url);
    m['result'] = result.name;
    putIf(m, 'citations', citations);
    putIf(m, 'task', taskId);
    return m;
  }

  @override
  ResearchEntry touched(Stamp stamp) => ResearchEntry(
    id: id,
    created: created,
    changed: stamp,
    notes: notes,
    origin: origin,
    question: question,
    personIds: personIds,
    searched: searched,
    repositoryId: repositoryId,
    sourceId: sourceId,
    url: url,
    result: result,
    citations: citations,
    taskId: taskId,
  );
}

enum TaskStatus { open, doing, done, dropped }

/// Something still to find out.
final class Task extends Record {
  const Task({
    required super.id,
    required super.created,
    required super.changed,
    super.notes,
    super.origin,
    required this.title,
    this.personIds = const <String>[],
    this.status = TaskStatus.open,
  });

  factory Task.fromJson(JsonObject json, CommonFields c) => Task(
    id: c.id,
    created: c.created,
    changed: c.changed,
    notes: c.notes,
    origin: c.origin,
    title: json.requireString('title'),
    personIds: json.strings('people'),
    status: json.choice('status', TaskStatus.values, TaskStatus.open),
  );

  final String title;
  final List<String> personIds;
  final TaskStatus status;

  @override
  RecordKind get kind => RecordKind.task;

  @override
  Map<String, Object?> body() {
    final m = <String, Object?>{'title': title};
    putIf(m, 'people', personIds);
    m['status'] = status.name;
    return m;
  }

  Task copyWith({
    String? title,
    List<String>? personIds,
    TaskStatus? status,
    List<String>? notes,
    Stamp? changed,
  }) => Task(
    id: id,
    created: created,
    changed: changed ?? this.changed,
    notes: notes ?? this.notes,
    origin: origin,
    title: title ?? this.title,
    personIds: personIds ?? this.personIds,
    status: status ?? this.status,
  );

  @override
  Task touched(Stamp stamp) => copyWith(changed: stamp);
}
