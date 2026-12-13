# 9. A map of lives

**Status:** accepted

## Context

The person wants to see their family's lives on a map: where someone was
born, lived, married and died, and where the generations before them came
from. Places in a tree mostly have no coordinates — a GEDCOM file from
Gramps gave 15 of 28 — and a map needs them.

## Decision

**A section of its own, Kaart, in three views**, with a list beside the map
that moves it:

* *Levensloop* — the chosen person's events with a place, numbered in the
  order they happened and joined by a dashed route; the family's events
  (a marriage) among them.
* *Voorouders* — where the person and their ancestors were born, as many
  generations back as chosen, each generation its own colour, each
  ancestor joined to their child: the family's movements over time.
* *Alle plaatsen* — every place on the map, sized by what happened there;
  picking one lists it, and a name in the list shows that person's life.

The person's page opens their life on the map, and a place's page shows a
small map of it.

**Where an event is.** `Geography` in `voorouder_core` puts an event at
its place's coordinates, or — when the place has none — at those of the
nearest place it is in, as long as that is a municipality or smaller,
drawn hollow as approximate. A province's middle says nothing of where a
village is, so nothing is drawn then.

**Coordinates looked up on request.** The places events happened at that
have no coordinates are counted on the map ("13 plaatsen zonder
coördinaten"), and looked up in OpenStreetMap's Nominatim when the person
asks: one a second, as its policy asks, under the app's own name, each
found shown with Nominatim's full name for it to be checked — "Velp" alone
may be the one in Gelderland or in Brabant — and kept only when accepted.
Only the place's name, as "Velp, Rheden, Gelderland", leaves the computer.

**The map** is `flutter_map` over OpenStreetMap's own tiles, quietened to
the app's tones by a colour matrix — a little of the colour kept, the
paper mixed in; in the dark, light turned dark — kept on this computer
(`$XDG_CACHE_HOME/voorouder/tiles`, at most 300 MB), credited as the
licence asks. CARTO's quieter tiles were the first choice; they now need a
key.

## Consequences

The map needs the internet for tiles not yet seen, and for looking up
places; everything else of the app works without it. Tiles are fetched as
a person looks, never in bulk, which OpenStreetMap's tile policy allows for
an app of one person; a heavier use would need a tile service of its own.
