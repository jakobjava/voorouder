# 2. The tree folder is the truth

**Status:** accepted

## Context

The person wants the tree in a folder they choose — one OneDrive keeps on
each of their computers — and wants agents to work on it while the app is
open. aantekening keeps its notes in a SQLite database beside the app and
mirrors them into such a folder, both ways, with an outbox and triggers
(its ADR 19): a database cannot be what a sync service copies.

A family tree is small beside a notebook of drawings: a large one is fifty
thousand people, a few kilobytes each. Everything about it fits in memory.

## Decision

**A file per record, and no database.** The folder holds a JSON file for
each person, family, place, repository, source, citation, media, search,
task and proposal ([file-format.md](../file-format.md)), and the files
media show, named by their contents. The app reads them all as it opens a
tree and holds them in a `FamilyTree`; what the app and agents ask of the
tree is a lookup in memory. Search is a scan of folded names, which is
quick enough at this size.

**Every writer checks before writing.** A file is written over only if it
is as it was last read or written here; otherwise `ChangedElsewhere` is
thrown with what the file now holds, and the writer reads again. Files are
written atomically. The folder is watched, and looked at every thirty
seconds, and what changed is read in.

**A sync service's conflict copies** — a file whose name is not an id but
which holds a record — are listed for the person to settle, never merged
silently. **Deleting** moves the file to `bin/`, inside the tree folder so
every computer has it.

Records are values: `copyWith`, then store. Who a person's parents and
children are is said only in families, so a change of family is one file.

## Consequences

The app, `voorouder-mcp` and the app on another computer are all just
programs with the folder open; none is special. Opening a tree costs a read
of every file (a tenth of a second for a hundred people); if large trees
open slowly, a cache beside the app can hold what the files held, checked
by their sizes and times, without changing the folder.

A sync service uploads many small files where one would do. For a tree,
which changes a record at a time, that is what it handles best.
