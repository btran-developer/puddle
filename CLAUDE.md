# Working on Puddle

Native Swift 6, macOS 26 or later, SwiftPM. One third-party dependency: Sparkle, for updates, reached only from `Updates.swift`. Puddle uses the internet for nothing else.

**Read `docs/lessons.md` before you change anything.** When something goes wrong, surprises you or takes a second try, add it there in the same change.

- **Backlog:** what to build next is in one list, [Puddle backlog](https://claude.ai/artifact/Gu3B19ReyVxkGZGJ4WC8uZ), a sheet that Bill reorders. Without another request, take the top item that isn't waiting for Bill.
  An item there is no go-ahead for anything that needs one. New ideas and bugs go into the list, with the next free number, and a number never changes. End a commit for an item with a line such as `Backlog: 5`,
  and set the item to Done once it is merged. If you can't open the sheet, say so and ask, and don't guess what is on it.
- **Where code goes:** a decision goes in `PuddleCore`, with a test. Whatever needs macOS goes in `Puddle`. `Pond` is the only code that moves captures.
- **Files are the only record.** What somebody moves in Finder or FXer counts, so never keep a list beside them.
- **Packs** are folders in `Packs`, with a note in a `.txt` beside what it is about. Only a person starts, finishes or throws away a pack. Stills and reports are made again when needed, in `Scratch`, and kept nowhere else.
- **Words read in captures** are kept in one file in Application Support, only for search, and forgotten with their capture.
- **Agents can ask and add, nothing else.** They never keep, clear or put back a capture. The answer to Puddle's question is a person's, and "Don't Allow" is the default button.
- **Never lose a file.** Never overwrite, never delete, only the Trash. When in doubt, a capture stays.
- **Move only captures** that `CaptureSign.made` recognises, and older ones only when somebody asks.
- **Don't change macOS settings**, such as where it saves captures.
- **Keep test versions inside this folder.** `scripts/build.sh --name idea` puts one in `dist/idea`. **About Puddle** in the menu says whether a release or a test build is running, and `Puddle --about out.png [--dark]` draws that for the app it is run from. Never put a build, picture or note beside this folder: other projects live there.
- **How it feels to use:** `docs/ux.md` has ten principles for whatever a person sees or does. Read them before you design something, and when one can't be followed, say which and why in the pull request.
- **Look:** the window is plain, so that captures are the most colorful thing in it. The frog and the water live in `PondView` and the menu bar icon, follow `Scenery`, never move by themselves,
  and never say more than the words beside them.
- **The manual** is `docs/manual.md`, for people and for agents, who get it from `puddle manual`. Whatever changes what a person can see or do changes it in the same pull request, also its list of what Puddle doesn't do.
  Bold there means a name or button in the app, and `ManualTests` fails when the app has no such words. It can't tell whether the steps are right.
- **Voice:** the frog greets and warns, in `Voice.swift`. Buttons, settings and errors use plain words.
- **Before you finish:** `scripts/check.sh`, and `scripts/build.sh` on a Mac, which also runs `--check` in the app.
- **After changing what agents can do, or the words that tell them,** and before a release: `scripts/build.sh --test`, then on the Mac `node ../agent-test-runner/run.ts scenarios/notes-round`, and the same with `scenarios/not-yet-round`,
  where the person turned the first fix down. A real Claude Code does each with a test copy, about 4 minutes and $0.30 of the plan at list price. Never beside a test of FXer or Beaky. Put the results in the pull request, such as
  "notes round: 3 of 3, not-yet round: 3 of 3". After changing the manual's words for agents, also `scenarios/manual-questions`, where one answers questions about Puddle while it is closed. `scenarios/shared` holds what both use.
- **Releasing:** `scripts/ship.sh`, by `docs/release.md`. Never run `--publish`, or make a key or certificate, without the owner's own yes. `ship.sh`, `ship-test.sh` and `first-open.txt` are FXer's: mend them there, and copy them.
  After changing `Updates.swift`, the signing or Sparkle: `scripts/rehearse.sh`.
- `Puddle --picture out.png [--update] [--latest] [--dark] [--new] [--empty] [--packs] [--pack] [--recording] [--results] [--undo] [--search WORDS]` draws the window with made-up captures, `Puddle --menu-bar out.png` the icon with each of its signs, `Puddle --stills out.png` the stills of a made-up recording, `Puddle --film out.mov` that recording, `Puddle --tabs out.png [--dark]` each tab right after the click and a second later, and `Puddle --report out.pdf [--tall]` a made-up pack. It doesn't touch your own.

## Commits and pull requests

By [Conventional Commits](https://www.conventionalcommits.org/en/v1.0.0/), as in FXer. Older commits stay as they are, and nobody rewrites a branch for this.

    fix(pins): keep the words after an empty pin

    Why, and what a reader of the change should know.

- `type(scope): what it does`, in small letters except for names, as an order ("add", not "added"), without a full stop, 72 characters at most. Everything else goes into the body.
- **Types:** `feat` something new for the person, `fix` a fault that a person could meet, `perf` faster, `refactor` nothing changes for the person, `test` only checks, `docs` README, lessons or rules, `build` scripts and packaging, `ci` GitHub's checks, `chore` the rest.
  A feature with its tests, pictures and README lines is one `feat`.
- **Scope** is optional: one word for the part, such as `captures`, `packs`, `pins`, `compare`, `search`, `agents`, `pond`, `icon`, `menu`, `settings`.
- `!` before the colon marks what takes something away or changes a habit, such as a renamed command: `feat(agents)!: rename puddle add to puddle hand`. The body says what people do instead.
- A pull request's title has the same form, and so does the first line of the commit that merges it. GitHub suggests "Merge pull request …", so replace that with the title. Bringing `main` or another branch into yours keeps git's own "Merge …".

## Names of branches

    feat/compare-pictures    fix/empty-pin    docs/branch-names    chore/release-0.2.0

- `type/short-name`, as in FXer: a type from the list above, a slash, and two to four words that say what the branch is about, in small letters with hyphens. No thread id, no person's or agent's name.
- One branch for each piece of work. Branches from before this rule keep their names.
- **From a session on the Mac:** some may push only to a `claude/project-thread-…` branch of their own. Then that one is only a way to GitHub: the session says which commit it pushed, and the cloud thread that sent it
  brings the same commit to the properly named branch, with `git fetch origin claude/project-thread-ID && git push origin FETCH_HEAD:refs/heads/fix/empty-pin`.
  Git refuses that if the named branch has something else by now: then merge, and never force it. A pull request always comes from the named branch.
- **After merging** the branch can go. Claude's cloud sessions can't delete branches, so don't try another way. Name what is left over in the last report, and Bill deletes it on GitHub.
