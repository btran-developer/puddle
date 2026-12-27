# Puddle

A Mac menu bar app that picks up your screenshots and recordings, and clears the ones you don't keep.

- New captures move from the Desktop, or wherever macOS saves them, to `Pictures/Puddle/Captures`.
- Unkept ones go to the Trash after 7 days, with a day's warning. Nothing is ever deleted straight away.
- Keep moves a capture to `Pictures/Puddle/Kept`. So does dragging it there in Finder or FXer.
- Search finds a screenshot by its name or by the words inside it, which are read on your Mac. Recordings are found by name only.
- Agents can ask for a capture with a small command, `puddle latest`, `puddle find` and `puddle add`. Puddle asks you once for each project.
  Turn it on in the menu under Agents. It guides agents that behave, and is no lock: one that may read your files could open the folder itself.
- No account, no cloud, no internet.

Build it with `scripts/build.sh`, then open `dist/current/Puddle.app`. It needs macOS 26 and Swift 6.2, and Xcode isn't needed.
`scripts/check.sh` checks the rules and runs the tests, on a Mac or on Linux.
