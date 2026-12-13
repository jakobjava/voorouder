# 8. The app: sections of one window

**Status:** accepted

## Context

The first app has to show a tree and let the person build it: people and
their lives, families, charts to move through, sources, places. It is
used at a desk, beside archive websites, on Linux.

## Decision

**One window, seven sections**, chosen in a sidebar: *Personen* (a list
to search beside the person's page), *Stamboom* (the charts), *Kaart* (the
map, ADR 9), *Onderzoek* (tasks and the research log), *Voorstellen* (what
agents propose, ADR 10), *Bronnen*
(sources beside a source's page) and *Plaatsen* (places inside places
beside a place's page). Everything that names a person, a source or a
place goes to it on a click. A chart is of the person chosen; clicking a
box makes that person the chart's, double-clicking opens their page, and
an empty box adds the parent missing there.

**Editing is done in dialogs**, each a form with Opslaan, Annuleren and,
for what exists, Verwijderen: a person's names, sex and whether they are
living or private; an event, with its date read back as it is understood
("Gelezen als: ca. 1725"), its place typed as "Velp, Rheden, Gelderland" and
made where it is new, and its sources cited in place — a source named that
does not exist yet is made. Adding a relative asks for a new person, while
offering those already in the tree whose names match.

**State is plain.** `AppState` and `TreeSession` are `ChangeNotifier`s, and
`SessionScope` an `InheritedNotifier`: the tree is in memory and every
change comes through the store's one stream, so nothing more is needed.
What a change writes is worked out by functions in `edits.dart`, apart from
the widgets, and saved in one call; if a file changed elsewhere meanwhile,
the tree is read again and the person told, and nothing is overwritten.

**Looks.** Paper tones, one green accent, IBM Plex Sans, no ripples, no
animated page changes; boxes in charts tinted by sex. Light, dark, or as
the system is: chosen with the button beside the app's name, remembered in
the settings (`appearance`).

## Consequences

The window is plain and quick to learn, and every part of it is reachable
from every other. Undo is not built yet; until it is, deleting puts things
in the bin, which keeps them.
