# RunningCard

**Scope:** general, for any app. Examples in this card come from komando, the first app built on Glamor; the part does not depend on them.

Something the app keeps going, such as a connection, a forward or a job: what it is, where it goes, its state and for how long. Not in the Swift package yet: an app builds it on `HoverCard`.

**Provide:** a symbol and tint (the family's), a title, one line in mono (kind, `→ target` or the command), a chip word with its tone, and relative-time meta.

- Use the chips Up or Open (`ok`), Stopped (`danger`) and Job (`text2`). The chip alone says the state: no status dot beside the title, so the same fact is not shown twice.
- Lay the cards out in adaptive columns of at least 248, and show "All n jobs" past six.
