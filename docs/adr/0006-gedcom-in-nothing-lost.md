# 6. GEDCOM in, nothing lost

**Status:** accepted

## Context

The person's tree is in Gramps, which they want to leave. GEDCOM is how
every genealogy program exports; the files differ by program and decade:
character sets (ANSEL before Unicode), tags of their own (`_UID`, `_FREL`),
dates outside the standard, places as one line of text.

## Decision

**GEDCOM 5.5.1 is read, leniently**, with what GEDCOM 5.5 and 7 share with
it. No Gramps XML: a GEDCOM export of Gramps carries what the person's tree
holds.

* Characters: a byte-order mark, else the header's `CHAR` — UTF-8, UTF-16,
  ANSEL (its accents put with their letters), else Windows-1252.
* Lines: blank lines, leading spaces, any line ends, level jumps and lines
  broken without `CONT` are read, and warned of.
* Names: the tussenvoegsel is the `SPFX`, or split from the surname by a
  list of Dutch, German and Romance prefixes.
* Places: "Velp, Rheden, Gelderland, Nederland" becomes four places, each
  inside the next, each made once; their kinds from the header's
  `PLAC FORM`, else countries and provinces by name; `MAP` coordinates on
  the innermost.
* Sources: source records with their repositories; a citation for each
  different `SOUR` line under a fact, made once however often it is cited;
  a source written out in place becomes a source.
* Media: their files found as written, or by name beside the GEDCOM file,
  and kept in the tree.
* **What is not understood is kept**: as GEDCOM lines in the record's
  `origin.extra` or the event's `gedcom`, counted in the import's report, so
  an export can give it back.

## Consequences

An import is a new tree, or records added to one; it is not a merge. A
second import of the same file adds everyone again; finding duplicates is
work of its own (roadmap). GEDCOM export is to come, and will write back
the lines kept.
