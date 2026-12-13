# Architecture

## Shape of the system

`voorouder` is a pub workspace: Dart packages under one Flutter app, and
beside it one command-line program, `voorouder-mcp`. Dependencies point one
way.

```
        app/voorouder (Flutter)          voorouder-mcp (command line)
              │      │                         │
              │   _charts                      │
              ▼      ▼                         ▼
           _store ◄──────────────────────────────
              │  └──► _gedcom
              ▼          │
            _core ◄──────┘          pure Dart: model, dates, the tree
```

Only the app needs Flutter. Everything an agent needs — the model, the
folder, GEDCOM — runs in plain Dart, so `voorouder-mcp` is a small program
built with `dart build cli`.

* **`voorouder_core`** — the records ([file-format.md](file-format.md)), as
  immutable values with `copyWith`; `GenDate`, genealogical dates; names
  folded for search (`foldForSearch`, `nameKey`); `FamilyTree`, all of a
  tree's records in memory with what joins them looked up — parents,
  partners, children, ancestors by Ahnentafel number, descendants, places
  within places, what cites what; `LivingEstimate`, who may be living; and
  `Geography`, events put on the map — a life's stops, the ancestors'
  birthplaces, every place with what happened there (ADR 9); `Kin`, how
  two people are related; `Timelines`, a life among the family's;
  `Duplicates`, people who may be one, and merging them; the changes the
  app and agents make (`changes.dart`: people added to families, places
  made from their names); and proposals gathered and made over the tree as
  it is when accepted (`ProposalBuilder`, `resolveProposal`,
  `mergeRecords`).
* **`voorouder_gedcom`** — GEDCOM 5.5.1 (and what 5.5 and 7 share with it)
  read into records: character sets (UTF-8, UTF-16, ANSEL, Windows-1252), a
  lenient line parser, the importer, and the exporter (`exportGedcom`,
  GEDCOM 5.5.1 in UTF-8). Nothing imported is lost: what is not understood
  is kept, as GEDCOM lines, in the record it was in, and written out again.
* **`voorouder_store`** — the tree folder. `TreeFolder` reads and writes its
  files; `TreeStore` is a tree open: the folder and the `FamilyTree` kept in
  step, every change written and announced, changes from elsewhere read.
  `Settings` is what this computer remembers: which tree is open.
* **`voorouder_charts`** — chart layouts as plain geometry, without
  Flutter, tested as numbers: the kwartierstaat (`pedigreeChart`, boxes by
  Ahnentafel number, room left for parents not known), the waaier
  (`fanChart`, rings of segments, the narrow inner rings written across,
  the wide outer ones along the radius), the parenteel
  (`descendantChart`, parents centred over their children, no two boxes
  overlapping), and the zandloper (`hourglassChart`, the kwartierstaat to
  the right, descendants to the left).
* **`voorouder_mcp`** — `voorouder-mcp` (ADR 10): the Model Context
  Protocol over standard input and output (`McpServer`), and the tools an
  agent researches with (`treeTools`), reading the tree as `Privacy` lets
  it — never the living or the private — and proposing what it found
  (`buildProposal`).
* **`app/voorouder`** — the app (ADR 8). `AppState` is the app: no tree
  open, or a `TreeSession`, which holds the `TreeStore` and what is shown
  of it — the section, the person chosen, the chart — and is given to the
  widgets by `SessionScope`, rebuilding them as the tree changes.
  What a change writes — a parent added to the family the child was born
  into, a place made inside the places already known, a person deleted out
  of their families — is worked out in `voorouder_core`'s `changes.dart`,
  which agents' proposals use too. `TreeSession` keeps what was changed,
  to undo (Ctrl+Z), and accepts and rejects proposals. Pages: `people/` (the list and a person's
  page, `PersonActions` what can be done to a person), `charts/`, `map/`
  (the map, its tiles, and coordinates looked up in Nominatim),
  `research/` (tasks and the research log), `proposals/` (what agents
  proposed, told in Dutch), `media/` (a photo, and who is where in it),
  `sources/`, `places/`, `welcome/`, `shell/` (the sidebar, export,
  duplicates); `dialogs/` the forms.

## The tree folder is the truth

A tree is a folder with a file per record (ADR 2). There is no database:
the app reads every file as it opens the tree — a tree of a hundred people
opens in a tenth of a second, and one of fifty thousand should open in
seconds — and holds them in a `FamilyTree`.

Several programs have one folder open at once: the app, `voorouder-mcp`
for each agent, and through a sync service the app on another computer.
Each writes its own changes to the files and reads the others':

* **Writing.** A record is written to a file beside its own, flushed, and
  moved over it, so whoever reads finds the old file or the new one. Before
  writing, the store checks that the file is as it last read or wrote it;
  if not, someone else changed it, and the write is refused
  (`ChangedElsewhere`, holding the record as it now is) rather than losing
  their change.
* **Reading.** The store watches the folders (inotify), and looks every
  thirty seconds as well. A file whose size or time changed is read, and
  if its contents changed, put in the tree; a file gone takes its record
  out. Each change is announced on `TreeStore.changes`, marked as from
  elsewhere.
* **Conflicts.** When two computers change one file before either has the
  other's change, the sync service keeps both: the second as a copy beside
  it, `<id>-LAPTOP.json` or the like. Such a copy is any record file whose
  name is not an id; the store lists it in `conflicts` for the person to
  settle, keeping either version or one made of both.
* **The bin.** Deleting moves a record's file to `bin/`, in the tree folder
  so that every computer has it, from where it can be restored.

## What agents may see

`LivingEstimate` decides who may be living: a person is living unless a
death, burial, cremation or probate is recorded, or they were born more than
110 years ago. Without a birth or baptism, the year is estimated — from
their own events (a marriage at 25, anything else at 20), else from their
partner's or a sibling's, else a parent's plus 30 years or a child's minus
30, as far through the tree as it takes. Nothing to go on means living.
A person's record can say otherwise (`living`), and can be kept from agents
whatever their dates (`private`). `voorouder-mcp` serves neither living nor
private people (ADR 5).

## Testing

`dart tool/check.dart` runs what CI runs: formatting, analysis, and every
package's tests.

Each package has its tests beside it (`dart test`). The GEDCOM tests read a
made-up file, `test/fixtures/sample.ged`, which has the hard parts: names
with prefixes, every sort of date, places with coordinates, shared notes,
citations with transcriptions, sources written out in place, adoptions,
broken pointers, privacy. A real tree is read too when one is beside the
repository; it is never committed.

The app's tests build a made-up Dutch family (`test/demo_tree.dart`) in a
temporary tree folder. `app_test.dart` works the app as a person would —
adding a mother, an event with a new place and a source — and reads the
folder afresh to see it written; as files are written for real, the test
gives real time and the test's own clock turns in alternation
(`settle`). `screens_test.dart` draws every section, light and dark, in
the app's typeface, as pictures to look at.
