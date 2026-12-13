# 3. Facts cite sources

**Status:** accepted

## Context

The person wants to know, for anything in the tree, where it was found — and
so do the agents researching for them, who otherwise search the same
archive twice. Gramps and GEDCOM have the model genealogists settled on:
repositories keep sources, a citation says where in a source, and facts
name their citations.

## Decision

**Three levels.** A *repository* is where records are kept: an archive, a
website. A *source* is a body of records: "Burgerlijke stand Rheden,
geboorten", with its inventory number. A *citation* is one place in it:
"akte 12", with the record's date, a link, when the link was seen, the
record transcribed, its scans, and how far it can be believed (GEDCOM's
QUAY). Events, names, families, people and places name their citations;
the tree looks up the other way, what cites a citation.

**Events, not fields.** What happened — birth, baptism, banns, residence,
occupation, death — is a list of events, each with its date, place and
citations. Where someone lived is their residence events, ready for a map
and a timeline.

**Research is written down.** A search is a record: what was looked for,
where and how, and what came of it — *notFound* as much as *found* — with
the citations made. Tasks are what is still to find out.

## Consequences

Every fact can say where it came from, and every source what it was used
for. The cost is more records — a citation for each record cited — which
the app must make in a moment, from a URL or a scan, or people will not
make them.
