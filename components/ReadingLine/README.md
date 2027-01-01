# ReadingLine

**Scope:** general, for any app.

What a tab or a pane shows while it reads its content: a small spinner over a caption, in the middle of the room, then the content in its place. macOS. In Swift:

```swift
ReadingLine("Reading the services…", while: isReading) {
    CardList { rows }
}
```

**Provide:** what is being read, whether the read runs, and the content to show when it is done.

- It fills the room it is given. For a line beside other words, use **BusyLine**; for a list whose shape you know, **Skeleton**.
- `ReadingCaption("Reading the tables…")` is the spinner and the caption alone, drawn at once. Use it when you decide yourself when the wait shows, with `.waitHold(isReading, shown: $shown)`, which keeps the same two times.
- **VoiceOver** reads the caption once; the spinner has no name of its own.

- Motion: still reading → after delay-spinner (300 ms) the system's spinner and the caption show, then stay at least hold-spinner (500 ms), so a fast answer never flashes them. Reduce Motion: the same waits. iPhone: none, the part is macOS only.
