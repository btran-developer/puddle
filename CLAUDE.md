# Working on Puddle

Native Swift 6, macOS 26 or later, SwiftPM, no dependencies.

**Read `docs/lessons.md` before you change anything.** When something goes wrong, surprises you or takes a second try, add it there in the same change.

- **Where code goes:** a decision goes in `PuddleCore`, with a test. Whatever needs macOS goes in `Puddle`. `Pond` is the only code that moves captures.
- **Files are the only record.** What somebody moves in Finder or FXer counts, so never keep a list beside them.
- **Packs** are folders in `Packs`, with a note in a `.txt` beside what it is about. Only a person starts, finishes or throws away a pack. Stills and reports are made again when needed, in `Scratch`, and kept nowhere else.
- **Words read in captures** are kept in one file in Application Support, only for search, and forgotten with their capture.
- **Agents can ask and add, nothing else.** They never keep, clear or put back a capture. The answer to Puddle's question is a person's, and "Don't Allow" is the default button.
- **Never lose a file.** Never overwrite, never delete, only the Trash. When in doubt, a capture stays.
- **Move only captures** that `CaptureSign.made` recognises, and older ones only when somebody asks.
- **Don't change macOS settings**, such as where it saves captures.
- **Keep test versions inside this folder.** `scripts/build.sh --name idea` puts one in `dist/idea`. Never put a build, picture or note beside this folder: other projects live there.
- **Look:** the window is plain, so that captures are the most colorful thing in it. The frog and the water live in `PondView` and the menu bar icon, follow `Scenery`, never move by themselves,
  and never say more than the words beside them.
- **Voice:** the frog greets and warns, in `Voice.swift`. Buttons, settings and errors use plain words.
- **Before you finish:** `scripts/check.sh`, and `scripts/build.sh` on a Mac, which also runs `--check` in the app.
- `Puddle --picture out.png [--dark] [--new] [--empty] [--packs] [--pack] [--search WORDS]` draws the window with made-up captures, and `Puddle --report out.pdf` a made-up pack. It doesn't touch your own.
