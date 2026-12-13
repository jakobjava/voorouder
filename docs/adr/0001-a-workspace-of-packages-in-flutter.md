# 1. A workspace of packages, in Flutter

**Status:** accepted

## Context

voorouder needs a window with charts, photos and forms on Linux, perhaps
Android later; a program for agents beside it; and a model, a file format
and a GEDCOM reader that both share. aantekening, a note app by the same
hand, already does this shape of thing in Flutter: plain files in a folder
of the person's choosing, an MCP server beside the app, releases built on a
tag.

## Decision

**Flutter and Dart, as a pub workspace like aantekening's.** Pure-Dart
packages — `voorouder_core`, `voorouder_gedcom`, `voorouder_store`, later
`voorouder_charts` and `voorouder_mcp` — under one Flutter app. Only the
app needs Flutter, so `voorouder-mcp` is a small command-line program, and
everything but the screen is tested with `dart test`.

Linux first; Flutter keeps Android a build away. Windows is not a target.

## Consequences

One language and one toolchain across the app, the agents' server and the
tests, and aantekening's release workflow and packaging to start from.
Charts are drawn with Flutter's painter rather than a web library: their
layouts are computed apart from drawing, in a package of their own, so
they can be tested as numbers.
