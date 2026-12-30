# AlertDialog

**Scope:** komando only. This card draws one screen or kind of data of komando, the first app built on Glamor. Another app may copy the pattern, not the words.

A confirmation in Komando's sizes: 260 wide, the 48 logo, the title in `body-strong`, the message in `caption`, and full-width 32 buttons. In Swift, the system `.alert`, which draws the same parts. Not in the Swift package yet: an app uses the system `.alert`.

**Provide:** a title that names the risk, a message with the exact command or flag, and buttons that say what happens: the action first (destructive in `danger`), then Cancel.

- Motion: none of our own. The system's alert motion.
