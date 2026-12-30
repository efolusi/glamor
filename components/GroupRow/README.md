# GroupRow

**Scope:** komando only. This card draws one screen or kind of data of komando, the first app built on Glamor. Another app may copy the pattern, not the words.

**Retired.** The beginner review removed GROUPS from the sidebar: groups are a chip row on Hosts (All · production · staging · lab), and the ratio bars were decoration. Kept only until the Mac app drops it.

A group of targets in the sidebar: a dot for how much of it is protected, its name, a ratio and a thin bar. Not in the Swift package yet: an app draws it with its own view, from Glamor's parts and `G` tokens.

**Provide:** the group name, how many targets are in it, and how many are protected.

- The color follows the ratio: `ok` when all are protected, `warn` when some are, and `text3` when none are. The row is 40 high; the bar is `bar` (4) on `border`.
- The section label above is "GROUPS" in `section-label`. Rows are ordered by size and the help reads "3 of 4 protected".
