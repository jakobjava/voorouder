# 5. Agents propose, and do not see the living

**Status:** accepted — the server is to come

## Context

The person wants agents to research for them: search archives, read
records, and bring back what they find. An agent can be wrong — two men
called Jan Jansen in one village are a classic trap — and one wrong merge
spreads through every generation above it. And what an agent reads goes to
the company that runs its model; the person is most interested in earlier
generations, not in the living.

## Decision

**`voorouder-mcp`, a program beside the app**, serves the tree over the
Model Context Protocol on standard input and output, as aantekening-mcp
does. It finds the tree as the app does (`VOOROUDER_TREE`, else the app's
settings), opens it as another program with the folder open
(ADR 2), and reads what changed before each call.

**What an agent may write itself:** repositories, sources and citations,
and research entries — where it looked and what it found, including
nothing. These add to the tree without changing what it says about anyone.

**What it may only propose:** people, names, events, families and
relationships. A proposal is a record with a summary, the reasoning, and
the records as they would be — each with the fingerprint of the file it
was made from — and must cite what it rests on. The app lists proposals in
an inbox; the person accepts or rejects them, shown against the tree as it
is now.

**The living are not served.** People `LivingEstimate` takes to be living,
and people marked private, are left out of every answer: not found by a
search, not named in a family, not drawn in a chart. A family with a living
child is served without the child.

## Consequences

Agents can do the slow work — searching indexes, transcribing, citing —
while nothing they conclude enters the tree unread. The inbox is where the
person's attention goes, so it has to show a proposal's evidence plainly.
