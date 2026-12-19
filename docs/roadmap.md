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

## 2. The app — done (1.0)

- [x] Flutter app for Linux; first start: choose or make a tree folder, or
  import a GEDCOM file into a new one (ADR 8).
- [x] People: a list to search (`nameKey`), a person's page with names,
  events, family, sources, photos, notes; editing all of it.
- [x] Charts (`voorouder_charts`): kwartierstaat, waaier, parenteel; a
  click makes a person the centre, an empty box adds a parent.
- [x] Sources: sources and their citations to browse and edit, with what
  each is used for; citations made in the event dialog, a new source
  named as it is typed.
- [x] Places inside places, and what happened in each.
- [x] Photos and scans added to a person, kept in the tree folder.
- [x] Conflicts and damaged files shown, to settle.
- [x] Release: an Arch package and a Linux tarball on a `v*` tag.
- [x] Light, dark, or as the system is.
- [x] A map (ADR 9): a life as a route, where the ancestors were born,
  every place; coordinates looked up in OpenStreetMap on request.
- [x] Undo (Ctrl+Z), of everything done in the app since it opened.
- [x] An hourglass chart (zandloper).
- [x] Marking people in a photo.
- [ ] Printing and saving charts as PDF.
- [ ] Media of events and citations shown.
- [ ] Repositories listed on their own; places merged.
- [ ] Keyboard: search with Ctrl+F, move through the list with arrows.

## 3. Agents — done (1.0)

- [x] `voorouder-mcp` (ADR 5, 10): search and read people, families,
  places, sources; ancestors and what is missing among them; kinship; open
  tasks and the research log.
- [x] Agents add repositories, sources and citations, log searches and
  keep tasks directly; they propose facts, people and relationships.
- [x] The app's inbox of proposals: each shown with its evidence and
  reasoning, made over the tree as it is now, accepted or rejected whole.
- [x] Living and private people kept from agents.
- [x] Onderzoek: the research log and tasks in the app.
- [ ] Proposals accepted in part.

## 4. More

- [x] GEDCOM export, so nothing is ever stuck here; the living left out
  or kept to their names.
- [x] A timeline of a life, among the family's, with ages.
- [ ] The map through time (a slider of years).
- [x] Kinship: "achternicht, 1 generatie jonger".
- [x] Duplicates found and merged.
- [x] Dossier reports with editable LuaLaTeX projects and locally built PDFs.
- [ ] Android.
