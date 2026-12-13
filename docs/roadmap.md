# Roadmap

## 1. Foundation — done

- [x] The model: people, families, events, places, repositories, sources,
  citations, media, research, tasks, proposals (ADR 3).
- [x] Genealogical dates, read in GEDCOM, Dutch, German and English (ADR 4).
- [x] Names folded for search; Dutch spelling variants found as one.
- [x] The tree folder: atomic writes, changes from elsewhere, conflict
  copies, the bin (ADR 2).
- [x] Who may be living.
- [x] GEDCOM import, with media files found beside it (ADR 6).

## 2. The app

- [ ] Flutter app for Linux; first start: choose or make a tree folder, or
  import a GEDCOM file into a new one.
- [ ] People: a list to search (`nameKey`), a person's page with names,
  events, family, sources, photos, notes; editing all of it, with undo.
- [ ] Charts (`voorouder_charts`): pedigree, fan (half and full circle),
  descendants, hourglass; a click makes a person the centre.
- [ ] Sources: repositories, sources and citations to browse and edit; a
  citation made in a moment from a URL.
- [ ] Media: photos and scans added, shown, and people marked in them.
- [ ] Conflicts and damaged files shown, to settle.
- [ ] Release: an Arch package and a Linux tarball on a `v*` tag, as
  aantekening's.

## 3. Agents

- [ ] `voorouder-mcp` (ADR 5): search and read people, families, places,
  sources; relationship paths; open tasks and the research log.
- [ ] Agents add repositories, sources and citations, and log searches,
  directly; they propose facts, people and relationships.
- [ ] The app's inbox of proposals: each shown against the tree as it is
  now, accepted or rejected whole or in part.
- [ ] Living and private people kept from agents.

## 4. More

- [ ] GEDCOM export, so nothing is ever stuck here.
- [ ] A map of where people lived; a timeline of a life.
- [ ] A relationship calculator: "achterneef in de vierde graad".
- [ ] Duplicates found and merged.
- [ ] Reports: a person's life, a family's, as PDF.
- [ ] Android.
