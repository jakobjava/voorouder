# File format

A tree is a folder of JSON files, one for each record, written by people
and agents alike and read by both. This is format 1.

## The folder

```
voorouder.json             the tree: {"kind": "tree", "format": 1, "id", "name", "rootPerson"?, "notDuplicates"?, "created"}
people/<id>.json           families/  places/  repositories/  sources/
citations/<id>.json        media/  research/  findings/  dossiers/  tasks/  proposals/
files/<ab>/<sha-256>.<ext> the files media show, named by their contents
reports/<dossier-id>/<title>/  report.tex, images/, report.pdf and any project assets
bin/<folder>/<id>.json     deleted records
```

A dossier's reports are discovered directly from its folder. Each
ordinary project directory containing a nonempty `report.tex` or
`report.pdf` is listed. Its directory name is the report title. The tree
stores no absolute project paths. Generated files can be rebuilt locally.

Ids are ULIDs: 26 characters, sorting as they were made. A file in a
record folder whose name is not an id is a sync service's conflict copy,
or not voorouder's. Names starting with `.` are files being written.

Files are UTF-8 JSON indented by two spaces, ending in a newline, the keys
in the order below. What is empty, false or not known is left out.

## Every record

```jsonc
{
  "kind": "person",            // person, family, place, repository, source,
                               // citation, media, research, finding, dossier, task, proposal
  "format": 1,                 // a file of a newer format is left alone
  "id": "01M9QVKXWJ133QRBW83Y463RAJ",
  …                            // what is particular to the kind
  "notes": ["Markdown", "…"],
  "origin": {"file": "tree.ged", "xref": "@I0001@", "extra": ["1 _UID …"]},
  "created": {"at": "2026-12-13T14:06:28.241Z", "by": "user"},
  "changed": {"at": "…", "by": "agent:claude-code"}
}
```

`by` is `user`, `agent:<name>` or `import:<file>`. `origin` says where an
imported record came from; its `extra` holds the GEDCOM lines of it that
voorouder does not read, levels counted from the record's.

## Dates

Dates are text, as GEDCOM 5.5.1 writes them, read by `GenDate`:

| Written              | Means                                     |
|----------------------|-------------------------------------------|
| `10 FEB 2009`, `FEB 2009`, `2009` | that day, month, year        |
| `1750/51`            | a dual year: old style 1750, new 1751     |
| `ABT 1725`, `CAL 1725`, `EST 1725` | about, calculated, estimated |
| `BEF 1832`, `AFT 1832` | before, after                           |
| `BET 1840 AND 1845`  | some time between                         |
| `FROM 1900 TO 1910`, `FROM 1900`, `TO 1910` | a state lasting     |
| `JULIAN 5 MAR 1700`  | in the Julian calendar (GEDCOM 7's way)   |
| `INT 1725 (words)`, `(words)` | a date with words, or words only |

## Events

People and families hold their events:

```jsonc
{
  "id": "01M…",                 // so citations and proposals can name it
  "type": "birth",              // birth, baptism, death, burial, cremation,
                                // marriage, banns, engagement, marriageContract,
                                // divorce, annulment, residence, occupation,
                                // education, religion, emigration, immigration,
                                // naturalisation, census, probate, will,
                                // military, confirmation, firstCommunion,
                                // graduation, retirement, title, property,
                                // description, nationality, other
  "label": "militie-inschrijving", // what an `other` was, or a finer kind
  "date": "ABT 1725",
  "place": "<place id>",
  "value": "smid",              // what an occupation, religion, title… was
  "age": "34",                  // the age the record gave
  "cause": "…",
  "citations": ["<citation id>"],
  "notes": ["…"],
  "gedcom": ["1 _CUSTOM …"]     // GEDCOM lines of it not read
}
```

## Kinds

**person** — `names` (the first is the one known by), `sex` (`male`,
`female`, `unknown`), `events`, `living` (true or false when said; left
out to have it worked out), `private` (never shown to agents), `portrait`
(a media id), `citations`.

A name: `{"id", "type", "title", "given", "prefix", "surname", "suffix",
"nickname", "citations"}`. `type` is `birth`, `married`, `alias`,
`religious`, `adopted` or `unknown`. `prefix` is the tussenvoegsel —
`van der` — kept apart so that names sort by surname.

**family** — `partners` (one or two person ids), `type` (`married`,
`civilUnion`, `unmarried`, `unknown`), `children` (`{"person", "relation"}`,
relation `birth` when left out, else `adopted`, `foster`, `step`,
`guardian` or `unknown`), `events`, `citations`. Who a person's parents,
partners and children are is said here only, never in the person.

**place** — `name`, `type` (`country`, `province`, `region`,
`municipality`, `city`, `village`, `hamlet`, `parish`, `street`, `address`,
`building`, `farm`, `church`, `cemetery`, `unknown`), `parent` (the place
it is in), `latitude`, `longitude`, `otherNames` (`{"name", "language",
"period"}`), `citations`.

**repository** — where sources are kept: `name`, `type` (`archive`,
`library`, `church`, `museum`, `website`, `private`, `other`), `address`,
`url`.

**source** — a body of records: `title`, `type` (`civil`, `church`,
`population`, `notarial`, `court`, `military`, `tax`, `land`, `newspaper`,
`book`, `website`, `database`, `photo`, `gravestone`, `oral`, `personal`,
`other`), `author`, `publication`, `repository`, `callNumber`, `url`.

**citation** — where in a source: `source`, `page` ("akte 12"), `date` (of
the record), `url`, `accessed` (`2026-12-13`), `transcription`, `media`
(scans), `confidence` (`unreliable`, `questionable`, `secondary`,
`primary`; GEDCOM's QUAY 0–3).

**media** — `file` (`{"sha256", "extension", "mimeType", "size"}`, found at
`files/<first two of sha256>/<sha256>.<extension>`), `originalPath`,
`title`, `date`, `description`, `regions` (who is where:
`{"person", "left", "top", "width", "height"}` as fractions of the
picture; the whole picture when it is about the person), `citations`.

**research** — a search: `question`, `people`, `searched` (where and
how), `repository`, `source`, `url`, `result` (`found`, `partlyFound`,
`notFound`, `inconclusive`), `citations` (what was made of it), `task`.

**dossier** — a named investigation with a `title`, Markdown in the common
`notes` field, and `links` containing distinct IDs of people, sources,
citations, findings, searches or tasks. Linked findings include previous
assessments, subjects and citations. Searches include their subjects,
source, citations and task. Tasks include their subjects and citations
lead to their sources. These indirect links are resolved when reading.

**finding** — an assessment about one `person`, with a `claim`, `reasoning`,
`status` (unverified, probable, confirmed, disputed or disproved), and
`supporting` and `opposing` lists of citation IDs. A revision names the
`previous` finding and includes the full evidence for the new assessment.

**task** — `title`, `people`, `status` (`open`, `doing`, `done`,
`dropped`).

**proposal** — an agent's proposed changes: `summary`, `reasoning`,
`status` (`pending`, `accepted`, `rejected`), `changes`, `decided` (a
stamp). A change is `{"kind", "id", "base", "before"?, "record"}`: the
record as it would be (null to delete); `before`, the record as it was
when the change was made (none for a new record); and `base`, the SHA-256
of the record's file it was made from. When the file is still `base`, the
record is written as proposed; when it changed since, what the proposal
changed from `before` is made again over the record as it is now — lists
merged by what was added, changed and taken out, a field both changed
differently kept as it is now (`mergeRecords`).

`notDuplicates` in `voorouder.json` lists pairs of people said not to be
one — two ids joined by `+`, the smaller first — so they are not shown as
possible duplicates again.
