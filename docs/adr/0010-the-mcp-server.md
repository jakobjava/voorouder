# 10. The MCP server

**Status:** accepted

## Context

ADR 5 decided what agents may do: read the tree but not the living or the
private; add sources, citations and searches; propose the rest. This is
how `voorouder-mcp` does it.

## Decision

**One process per agent, over the folder.** `voorouder-mcp` opens the tree
folder the app opened last (`--tree` for another) as a second computer
sharing it would: it reads what changed in the folder before every call,
and writes records as files the app reads as they appear. It needs no
running app, and no database: two agents and the app at once are three
writers of one folder, kept apart by the fingerprint check of ADR 2.

**Tools for research, not for records.** Besides finding and reading
people, sources and places, an agent is given what a researcher asks:
`ancestors` by Ahnentafel number with the numbers not yet found,
`research_gaps` — what is missing among a person's ancestors, nearest
first — `kinship`, and `research_log`, read before searching so that
nothing is searched twice. Answers are JSON, with ids to name records by
and dates as GEDCOM writes them.

**What is written directly:** repositories and sources (an existing one by
the same name is answered instead of a second one), citations, research
log entries, tasks. These are evidence and notes; they change no fact.

**What is proposed:** everything about people and families, through one
tool, `propose`, taking a list of changes — `add_person`, `add_event`,
`change_event`, `add_name`, `set_sex`, `add_parent`, `add_partner`,
`add_child`, `cite`, `add_note` — applied in order to a view of the tree,
a person added as `new:<ref>` named so in later changes. One finding is
one proposal: a baptism naming a child and both parents is one proposal
of three people and a family, accepted or rejected whole. The changes are
worked out by the same functions as the app's (`changes.dart`), so a
parent proposed lands in the family a person's own click would have put
them in. Each record of a proposal keeps what it was (`before`) and its
file's fingerprint (`base`): accepted after the person changed the record
meanwhile, the proposal's change is made again over theirs, neither lost.

**The living stay hidden.** Every answer goes through `Privacy`: a person
estimated living or marked private is told as `hidden`, without id or
name; they cannot be searched for, read, or changed. A family of the
living shows only that it exists.

**Agents are named.** What an agent writes is stamped `agent:<name>`, the
name its client gives (`claude-code`), so the app can say who proposed
what and who searched where.

## Consequences

The app has two new sections: *Onderzoek* (tasks and the research log)
and *Voorstellen* (the proposals, each told in Dutch with its evidence
and reasoning). A proposal cannot yet be accepted in part; it is rejected
with a note instead, which the agent reads (`list_proposals`).
