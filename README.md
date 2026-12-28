# Puddle

A Mac menu bar app that picks up your screenshots and recordings, and clears the ones you don't keep.

- New captures move from the Desktop, or wherever macOS saves them, to `Pictures/Puddle/Captures`.
- Unkept ones go to the Trash after 7 days, with a day's warning. Nothing is ever deleted straight away.
- Keep moves a capture to `Pictures/Puddle/Kept`. So does dragging it there in Finder or FXer.
- A pack gathers captures and notes for one job, such as a bug. Start one under Packs, and new captures go in until you finish. Then copy it as a PDF for a teammate, or as text for an agent,
  with stills in place of recordings. A pack is a folder in `Pictures/Puddle/Packs`, its notes are text files, and it stays until you throw it away.
- Pin notes to a screenshot: click a spot and write what is wrong there. An agent gets the picture, a copy with the numbers drawn in, and each note with its place.
  The notes are kept with the file, and the picture itself stays as it was.
- Before and after: an agent puts a picture of its fix beside yours. You lay one over the other, and answer "Looks Right" or "Not Yet". What looks right is kept.
- Search finds a screenshot by its name or by the words inside it, which are read on your Mac. Recordings are found by name only.
- Agents can ask for a capture with a small command, `puddle latest`, `puddle find`, `puddle add`, `puddle pack`, `puddle notes` and `puddle answer`. Puddle asks you once for each project.
  Turn it on in the menu under Agents. It guides agents that behave, and is no lock: one that may read your files could open the folder itself.
- No account, no cloud, no internet.

Build it with `scripts/build.sh`, then open `dist/current/Puddle.app`. It needs macOS 26 and Swift 6.2, and Xcode isn't needed.
`scripts/check.sh` checks the rules and runs the tests, on a Mac or on Linux.

## License

[MIT](LICENSE)
