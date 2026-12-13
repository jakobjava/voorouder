# voorouder

*voorouder* is Dutch for ancestor: a hub for family history research on
Linux. Family trees to look at — ancestors, descendants, a fan of
generations — people with their names, events, places and photos, and for
every fact the source it was found in. Agents such as Claude Code research
alongside, through `voorouder-mcp`: they look things up, note where they
searched and what they found, and propose what they learned for you to
accept.

The app speaks Dutch.

## Principles

- **Every fact has its source.** A birth, a name, a marriage names the
  citations that say so: the record, the page, the scan, the link. A search
  that found nothing is written down too, so nobody looks there again in
  vain.
- **Your data is yours.** A tree is a folder of plain JSON files, one per
  person, family, place, source and so on, in a folder you choose — one that
  OneDrive, Dropbox or Syncthing keeps on all your computers. GEDCOM goes
  in, and comes out.
- **Agents propose, you decide.** An agent may add sources and log its
  searches; facts, people and relationships it only proposes, with its
  citations and reasoning, until you accept them. Living people are kept
  from agents.
- **Dates as records give them.** "ca. 1725", "vóór 1832", "tussen 1840
  en 1845", "1750/51": kept as said, placed in time as well as can be.

## Getting it

From [the releases](https://github.com/jakobjava/voorouder/releases):

- **Arch Linux:** `sudo pacman -U voorouder-…-x86_64.pkg.tar.zst`, then
  start it from the menu or with `voorouder`.
- **Other Linux:** unpack `voorouder-…-linux-x64.tar.gz` and start
  `voorouder/voorouder`; it needs GTK 3.

A release is made by pushing a tag of the app's version — `v1.0.0` for
`version: 1.0.0` in `app/voorouder/pubspec.yaml` — which builds both
(`.github/workflows/release.yml`, `packaging/`).

### Agents

`voorouder-mcp` comes with the app. It serves the tree the app opened last
(or `--tree FOLDER`) to agents over the Model Context Protocol. With
Claude Code:

```bash
claude mcp add voorouder -- voorouder-mcp     # Arch; else the path of voorouder/voorouder-mcp
```

Then ask, say, "find the parents of Jan van der Berg, born 1825 in Velp".
The agent reads the tree and what was searched before, searches the
archives, keeps the sources and citations it finds, notes every search —
also those that found nothing — and proposes what it learned. The
proposals wait under *Voorstellen* in the app, with the evidence and the
agent's reasoning, until you accept or reject them. People who may be
living, and people marked private, are hidden from agents.

On first start, open a tree folder, make a new one, or read a GEDCOM file
into a new one — in a folder OneDrive keeps, to have it on every computer.

## What it does

- **People**: names, events, families, photos (with who is where in them),
  notes and sources, all to edit; a life as a timeline among the family's,
  with ages; how anyone is related to the person the tree starts from
  ("achternicht, 1 generatie jonger").
- **Charts**: kwartierstaat, waaier, parenteel and zandloper.
- **Map**: a life as a route, where the ancestors were born generation by
  generation, every place; coordinates looked up in OpenStreetMap on
  request.
- **Sources** with what each citation is used for; **places** inside
  places.
- **Onderzoek**: tasks, and every search made — by you or an agent — with
  what came of it.
- **Voorstellen**: what agents propose, to accept or reject.
- GEDCOM in, and out — the living left out or kept to their names; people
  entered twice found and merged; undo (Ctrl+Z); light or dark.

See [docs/roadmap.md](docs/roadmap.md) for what is next.

## Development

```
packages/voorouder_core     the model, dates, names, the tree in memory (pure Dart)
packages/voorouder_gedcom   GEDCOM files read into records
packages/voorouder_store    the tree folder: read, written, watched, kept safe
packages/voorouder_charts   chart layouts as geometry
packages/voorouder_mcp      voorouder-mcp, the tree served to agents
app/voorouder               the app (Flutter, Linux)
docs/                       architecture, file format, decisions, roadmap
packaging/                  the icon, the desktop entry, Arch's PKGBUILD
tool/                       the checks, and generators
```

To build it, install the [Flutter SDK](https://docs.flutter.dev/get-started)
(3.47 or newer) and GTK 3's development files, then:

```bash
flutter pub get
cd app/voorouder
flutter run -d linux          # or: flutter build linux --release
```

Start with [docs/architecture.md](docs/architecture.md) and
[docs/file-format.md](docs/file-format.md); the reasons behind the main
choices are in [docs/adr/](docs/adr/).

To check everything — formatting, analysis, every package's tests — as CI
does:

```bash
dart tool/check.dart
```

To see the app's windows as pictures, in `app/voorouder/build/screens`:

```bash
cd app/voorouder
VOOROUDER_SCREENS=1 flutter test test/screens_test.dart
```

They show a made-up family; `VOOROUDER_SCREENS_TREE=<tree folder>` shows a
real one. `packages/voorouder_gedcom/test/real_tree_test.dart` also reads a
real tree, `tree.ged` beside the repository or `VOOROUDER_GED`, when there
is one. Family trees are never committed: they hold living people.

## Licence

MIT or Apache-2.0, at your choice.
