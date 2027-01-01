# BusyLine

**Scope:** general, for any app.

A spinner beside words while something runs, then your result in the same place. macOS. In Swift:

```swift
BusyLine(isBusy: isChecking, text: "Checking what can go…") {
    Text(result)
}
```

**Provide:** whether the work runs, the words, and the view to show when it is done. Optionally `label`, the spinner's name for VoiceOver (the default is "Working" in the person's language).

- The words show at once. The spinner's 16 square is kept free, so the words do not move when it joins them.
- For a busy view of your own, `HeldLoading(isBusy:) { spinnerShown in … } done: { … }` keeps the same two times: it shows your busy view while the work runs and while a shown spinner holds, and tells it when the spinner may show. `SpinnerSlot(shown:)` is the 16 square that holds the spinner.
- For a spinner with no words of its own, use **DelayedProgress**. For a list, use **Skeleton**.

- Motion: still busy → after delay-spinner (300 ms) the system's spinner shows, then stays at least hold-spinner (500 ms), so a fast answer never flashes it. Reduce Motion: the same waits. iPhone: none, the part is macOS only.
