# ParentChain

**Scope:** general, for any app.

The processes that started a program, nearest first, on a rail. In Swift: `ParentChain([.path("/usr/bin/bash"), .notRecorded])`, Mac and iOS.

**Provide:** the full paths in order, and `.notRecorded` where the source has no more (a CLI's `unknown`). Glamor says "(earlier not recorded)" itself, in English or Indonesian.

| Item | Mac | iOS |
|---|---|---|
| Rail | 2 (`G.Line.strong`) in `border`, 12 before the words (`G.Space.s12`) | same |
| Row gap | 6 (space-1.5) | same |
| Name | the path's last part, `bodyStrong` | `bodyStrong` |
| Path | `mono` in `text3`, wraps after "/" and ".", never cut, no hyphens | `monoSmall` |

- One VoiceOver element per process, "bash, /usr/bin/bash"; an unrecorded parent reads "(earlier not recorded)" ("(sebelumnya tidak tercatat)").
- A long runner path (`/home/runner/actions-runner/cached/2.338.2/bin/Runner.Worker`) wraps in its column: its end tells two runners apart.
- Copy: the path is not selectable (its drawn form holds zero-width break points). "Copy" ("Salin") in the context menu, and as a VoiceOver action, copies the raw path.
- The rail is decoration; the order of the list says the order. No control, no motion.
- Gallery scene: `swift run GlamorGallery --scene connection`.
