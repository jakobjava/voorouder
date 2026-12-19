/// Editable LuaLaTeX projects travel with the tree. Never run TeX on
/// opening a tree: projects can contain arbitrary code.
library;

import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:voorouder_core/voorouder_core.dart';

import 'tree_folder.dart';

final class ReportProject {
  const ReportProject._(this.path, this.source, this.pdf);

  final String path;
  final DateTime? source;
  final DateTime? pdf;

  String get title => p.basename(path);
  String get texPath => p.join(path, 'report.tex');
  String get pdfPath => p.join(path, 'report.pdf');
  bool get sourceNewer =>
      source != null && pdf != null && source!.isAfter(pdf!);

  static bool validTitle(String name) =>
      name.isNotEmpty &&
      name == name.trim() &&
      !name.startsWith('.') &&
      !name.endsWith('.') &&
      !RegExp(r'[\\/:*?"<>|\x00-\x1f]').hasMatch(name);

  static Future<ReportProject> _read(String path) async {
    Future<DateTime?> modified(String name) async {
      final file = File(p.join(path, name));
      if (await FileSystemEntity.type(file.path, followLinks: false) !=
          FileSystemEntityType.file) {
        return null;
      }
      final stat = await file.stat();
      return stat.type == FileSystemEntityType.file && stat.size > 0
          ? stat.modified
          : null;
    }

    return ReportProject._(
      path,
      await modified('report.tex'),
      await modified('report.pdf'),
    );
  }
}

extension DossierReports on TreeFolder {
  Future<Directory?> _reports(Dossier dossier, {required bool create}) async {
    if (!Ulid.isValid(dossier.id)) {
      throw const FormatException('Ongeldig dossier.');
    }
    var dir = Directory(path);
    for (final segment in ['reports', dossier.id]) {
      dir = Directory(p.join(dir.path, segment));
      var type = await FileSystemEntity.type(dir.path, followLinks: false);
      if (type == FileSystemEntityType.notFound) {
        if (!create) return null;
        await dir.create();
        type = await FileSystemEntity.type(dir.path, followLinks: false);
      }
      if (type != FileSystemEntityType.directory) {
        throw FileSystemException('Geen gewone rapportmap', dir.path);
      }
    }
    return dir;
  }

  Future<List<ReportProject>> reports(Dossier dossier) async {
    final parent = await _reports(dossier, create: false);
    final projects = <ReportProject>[];
    if (parent == null) return projects;
    await for (final entry in parent.list(followLinks: false)) {
      if (entry is! Directory ||
          !ReportProject.validTitle(p.basename(entry.path))) {
        continue;
      }
      final project = await ReportProject._read(entry.path);
      if (project.source != null || project.pdf != null) projects.add(project);
    }
    return projects..sort((a, b) => a.title.compareTo(b.title));
  }

  Future<ReportProject> createReport(Dossier dossier, String title) async {
    if (!ReportProject.validTitle(title)) {
      throw const FormatException('Ongeldige rapportnaam.');
    }
    final parent = await _reports(dossier, create: true);
    final project = Directory(p.join(parent!.path, title));
    if (await FileSystemEntity.type(project.path, followLinks: false) !=
        FileSystemEntityType.notFound) {
      throw const FormatException('Deze rapportmap bestaat al.');
    }
    await project.create();
    final file = File(p.join(project.path, 'report.tex'));
    await file.create(exclusive: true);
    await Directory(p.join(project.path, 'images')).create();
    await file.writeAsString(_template(title));
    return ReportProject._read(project.path);
  }
}

String _template(String title) {
  final escaped = title.replaceAllMapped(
    RegExp(r'[$%&#_{}^~]'),
    (m) => switch (m[0]) {
      '^' => r'\textasciicircum{}',
      '~' => r'\textasciitilde{}',
      _ => '\\${m[0]}',
    },
  );
  return r'''% Run twice in this folder: lualatex -no-shell-escape report.tex
\documentclass[11pt,a4paper]{article}
\usepackage{graphicx}
\graphicspath{{images/}}
\title{''' +
      escaped +
      r'''}
\author{}
\date{\today}
\begin{document}
\maketitle

\section*{Onderzoeksvraag}
% Welke vraag staat centraal?

\section*{Bevindingen}
% Verwijs per bewering naar de bron, met vindplaats en paginanummer.
% \includegraphics[width=\linewidth]{scan.jpg}

\section*{Onzekerheden}
% Benoem tegenstrijdig bewijs en open vragen.

\section*{Bronnen}
% Vermeld archief, inventarisnummer, vindplaats en raadpleegdatum.
\end{document}
''';
}
