/// GEDCOM's lines, as the tree of records and their parts they make.
library;

/// A GEDCOM line and the lines beneath it.
final class GedcomNode {
  GedcomNode(this.tag, {this.xref, this.value = '', this.line = 0});

  /// The tag, in capitals: `INDI`, `BIRT`, `_UID`.
  final String tag;

  /// The record's cross-reference, as `@I1@`, for a record line.
  final String? xref;

  /// The value, with `CONT` and `CONC` lines joined to it.
  String value;

  /// The line number in the file, from 1.
  final int line;

  final List<GedcomNode> children = <GedcomNode>[];

  /// The value as a pointer (`@F1@`), or null.
  String? get pointer =>
      value.length > 2 && value.startsWith('@') && value.endsWith('@')
      ? value
      : null;

  /// The first child with [tag].
  GedcomNode? child(String tag) {
    for (final c in children) {
      if (c.tag == tag) return c;
    }
    return null;
  }

  /// The children with [tag].
  Iterable<GedcomNode> all(String tag) => children.where((c) => c.tag == tag);

  /// The value of the first child with [tag], trimmed; null when there is
  /// none or it is empty.
  String? text(String tag) {
    final v = child(tag)?.value.trim();
    return v == null || v.isEmpty ? null : v;
  }

  /// This node and its children as GEDCOM lines, this one at [level].
  List<String> toLines([int level = 0]) {
    final out = <String>[];
    void write(GedcomNode n, int l) {
      final head = StringBuffer('$l ');
      if (n.xref != null) head.write('${n.xref} ');
      head.write(n.tag);
      final parts = n.value.split('\n');
      if (parts.first.isNotEmpty) head.write(' ${parts.first}');
      out.add(head.toString());
      for (final more in parts.skip(1)) {
        out.add(more.isEmpty ? '${l + 1} CONT' : '${l + 1} CONT $more');
      }
      for (final c in n.children) {
        write(c, l + 1);
      }
    }

    write(this, level);
    return out;
  }

  @override
  String toString() => toLines().join('\n');
}

/// A problem found while reading a file, and where.
final class GedcomWarning {
  const GedcomWarning(this.line, this.message);

  /// The line number, from 1; 0 when it concerns the whole file.
  final int line;
  final String message;

  @override
  String toString() => line == 0 ? message : 'regel $line: $message';
}

/// Reads GEDCOM text into its records: the level-0 lines and all beneath
/// them.
///
/// Lenient, as files from forty years of programs need: blank lines,
/// leading spaces, Windows and old Mac line ends, and levels that jump are
/// all read; a line that cannot be read at all is warned of and skipped.
(List<GedcomNode>, List<GedcomWarning>) parseGedcom(String text) {
  final records = <GedcomNode>[];
  final warnings = <GedcomWarning>[];
  final stack = <GedcomNode>[];
  final pattern = RegExp(
    r'^\s*(\d+)\s+(?:(@[^@\s]+@)\s+)?([A-Za-z0-9_]+)(?:\s(.*))?$',
  );
  final lines = text.split(RegExp(r'\r\n|\r|\n'));
  for (var i = 0; i < lines.length; i++) {
    final raw = lines[i];
    if (raw.trim().isEmpty) continue;
    final m = pattern.firstMatch(raw);
    if (m == null) {
      // A line some programs break without CONT: joined to the last.
      if (stack.isNotEmpty) {
        stack.last.value += '\n$raw';
        warnings.add(
          GedcomWarning(i + 1, 'regel zonder niveau aan de vorige geplakt'),
        );
      } else {
        warnings.add(GedcomWarning(i + 1, 'onleesbare regel overgeslagen'));
      }
      continue;
    }
    final level = int.parse(m.group(1)!);
    final tag = m.group(3)!.toUpperCase();
    // "@@" is how GEDCOM writes an "@" that is not a pointer's.
    final value = (m.group(4) ?? '').replaceAll('@@', '@');

    if (tag == 'CONT' || tag == 'CONC') {
      if (stack.isEmpty || level == 0) {
        warnings.add(GedcomWarning(i + 1, '$tag zonder regel ervoor'));
        continue;
      }
      // Belongs to the line one level up.
      final target = stack[(level - 1).clamp(0, stack.length - 1)];
      target.value += tag == 'CONT' ? '\n$value' : value;
      continue;
    }

    final node = GedcomNode(tag, xref: m.group(2), value: value, line: i + 1);
    if (level == 0) {
      records.add(node);
      stack
        ..clear()
        ..add(node);
      continue;
    }
    if (stack.isEmpty) {
      warnings.add(GedcomWarning(i + 1, 'regel buiten een record'));
      continue;
    }
    if (level > stack.length) {
      warnings.add(
        GedcomWarning(i + 1, 'niveau $level na niveau ${stack.length - 1}'),
      );
    }
    final depth = level.clamp(1, stack.length);
    stack.removeRange(depth, stack.length);
    stack.last.children.add(node);
    stack.add(node);
  }
  return (records, warnings);
}
