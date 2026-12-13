# 7. The app speaks Dutch

**Status:** accepted

## Context

The person researches a Dutch family, in Dutch archives, and wants the app
in Dutch. The code, its documents and the file format are in English, as
in their other projects.

## Decision

**The app's words are Dutch, and only Dutch**, written in the app — no
translation framework until a second language is wanted. Files hold
language-free names (`birth`, `banns`, `civil`); the app gives them their
Dutch words (geboorte, ondertrouw, burgerlijke stand). Dates are shown in
Dutch by `GenDate.dutch`; GEDCOM warnings are Dutch, as the app shows them.

Agents see the language-free names and dates as GEDCOM writes them, which
every model reads; what they write in notes and transcriptions is in the
language of the record.

## Consequences

The model carries the Dutch notions a Dutch tree needs: the tussenvoegsel,
ondertrouw, the burgerlijke stand and the DTB books, the bevolkingsregister.
