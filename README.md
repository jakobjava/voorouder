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
  in, and will come out.
- **Agents propose, you decide.** An agent may add sources and log its
  searches; facts, people and relationships it only proposes, with its
  citations and reasoning, until you accept them. Living people are kept
  from agents.
- **Dates as records give them.** "ca. 1725", "vóór 1832", "tussen 1840
  en 1845", "1750/51": kept as said, placed in time as well as can be.

## Status

Early. Built so far: the model, the tree folder, and GEDCOM import, which
reads a Gramps export of 98 people without a warning. The app, the charts
and `voorouder-mcp` are next; see [docs/roadmap.md](docs/roadmap.md).

## Development

```
packages/voorouder_core     the model, dates, names, the tree in memory (pure Dart)
packages/voorouder_gedcom   GEDCOM files read into records
packages/voorouder_store    the tree folder: read, written, watched, kept safe
docs/                       architecture, file format, decisions, roadmap
tool/                       generators
```

Start with [docs/architecture.md](docs/architecture.md) and
[docs/file-format.md](docs/file-format.md); the reasons behind the main
choices are in [docs/adr/](docs/adr/).

To check everything:

```bash
dart pub get
dart analyze
for p in core gedcom store; do (cd packages/voorouder_$p && dart test); done
```

`packages/voorouder_gedcom/test/real_tree_test.dart` also reads a real
tree, `tree.ged` beside the repository or `VOOROUDER_GED`, when there is
one. Family trees are never committed: they hold living people.

## Licence

MIT or Apache-2.0, at your choice.
