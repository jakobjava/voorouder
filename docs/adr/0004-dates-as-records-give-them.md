# 4. Dates as records give them

**Status:** accepted

## Context

Few dates in a family tree are days. Records give years, ages from which a
year is worked out, "before" the date of a later record, ranges, the dual
years of the time the year began in March, Julian dates, and words. Gramps
exports some of these as GEDCOM does not (`about 1725`, `1750/1751`); people
type them in Dutch.

## Decision

**`GenDate` keeps what was said and places it in time.** It is a kind —
exact, about, calculated, estimated, before, after, between, from, to,
from–to, or words — and one or two day-month-year parts, each Gregorian or
Julian, perhaps a dual year. Files keep it as GEDCOM 5.5.1 writes it, with
GEDCOM 7's `JULIAN`; the app shows it in Dutch ("ca. 1725", "vóór 1832").
Its earliest and latest days, as Julian day numbers, sort and compare it.

**Reading never fails.** GEDCOM, and Dutch, German and English as people
write them — `ca.`, `omstreeks`, `tussen … en …`, `3. März 1811`,
`10-02-2009` (day first) — are read; what cannot be read is kept as words,
and an impossible day (31 February) too.

## Consequences

No date anyone wrote is lost or changed in meaning, and dates sort. Numeric
dates are read day first, as Dutch is written; an American month-first date
typed in would be misread, which the app shows by writing it back in words.
