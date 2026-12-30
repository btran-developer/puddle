# Puddle

A Mac menu bar app that picks up your screenshots and recordings, and clears the ones you don't keep. [Install it](#install), or [read the manual](docs/manual.md).

![Puddle's window, with four captures](docs/pictures/list.png)

- New captures move from the Desktop, or wherever macOS saves them, to `Pictures/Puddle/Captures`.
- Unkept ones go to the Trash after 7 days, with a day's warning that has a Keep button. Nothing is ever deleted straight away.
- Keep moves a capture to `Pictures/Puddle/Kept`. So does dragging it there in Finder or FXer.
- A pack gathers captures and notes for one job, such as a bug. Start one under Packs, and new captures go in until you finish. Then copy it as a PDF for a teammate, or as text for an agent,
  with stills in place of recordings. A pack is a folder in `Pictures/Puddle/Packs`, its notes are text files, and it stays until you throw it away.
- Pin notes to a screenshot: click a spot and write what is wrong there. An agent gets the picture, a copy with the numbers drawn in, and each note with its place.
  The notes are kept with the file, and the picture itself stays as it was.
- Turn a recording into stills: one picture for each time the screen changed, to paste into a bug report or give to an agent, which can't watch a movie.
- Before and after: an agent puts a picture of its fix beside yours. You lay one over the other, and answer "Looks Right" or "Not Yet". What looks right is kept.
- Search finds a screenshot by its name or by the words inside it, which are read on your Mac. Recordings are found by name only.
- Agents can ask for a capture with a small command, `puddle latest`, `puddle find`, `puddle add`, `puddle pack`, `puddle stills`, `puddle notes` and `puddle answer`. Puddle asks you once for each project.
  Turn it on in the menu under Agents. It guides agents that behave, and is no lock: one that may read your files could open the folder itself.
- Ask instead of reading: an agent that knows Puddle answers "can it do this?" and "how do I do that?" from the [manual](docs/manual.md) of the version you have. Any other agent can, too, if you give it that page.
- No account and no cloud. Your captures never leave your Mac. Puddle uses the internet for one thing: once a week it looks on its download page for a new version, and tells nothing about you.
  Switch that off in the menu with Keep Puddle Up to Date.

## Install

Needs macOS 26 or later and a Mac with Apple silicon (M1 or newer). Puddle is free.

**With Homebrew**, in Terminal:

```bash
brew install --cask btran-developer/tap/puddle
```

Homebrew asks once whether you trust it: press **y**. The install also takes off the mark that makes macOS stop apps Apple hasn't checked.

**Without Homebrew:** download `Puddle.dmg` from [Releases](https://github.com/btran-developer/puddle/releases/latest), open it, and drag Puddle onto Applications.
macOS stops it the first time, because it isn't registered with Apple. The note beside it says how to open it.

After that Puddle keeps itself up to date. A new version goes in when Puddle quits, or at once with Restart Puddle.

Can't see the frog in the menu bar? Open Puddle again, and its window comes up.

## Build it

Run `scripts/build.sh`, then open `dist/current/Puddle.app`. It needs macOS 26 and Swift 6.2, and Xcode isn't needed. A copy that you build looks for no updates.
`scripts/build.sh --test` makes a copy for tests in `dist/test`. It has its own folder, settings and Trash, and shares nothing with your own Puddle. `scenarios` holds what a real agent is asked to do with it, for
agent-test-runner, a tool that isn't public yet.
`scripts/check.sh` checks the rules and runs the tests, on a Mac or on Linux.

## License

[MIT](LICENSE)
