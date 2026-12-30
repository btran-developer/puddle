# Releasing Puddle

One command, and a yes:

    scripts/ship.sh

It raises the version by what the commits say, runs `scripts/check.sh`, builds and signs the app, makes the download and the signed feed, and saves all of it as a draft on GitHub that only you can see.
It downloads the draft again to compare it, shows what people will read, and asks. After a yes it brings the version to `main` with its tag, publishes, looks whether the feed is the new one, and tells Homebrew.

Without anybody at the keyboard it stops at the draft. `scripts/ship.sh --publish` goes on from there, and refuses when anything was committed since.
`scripts/ship.sh --trial` makes everything with a throwaway key, sends nothing and changes nothing.

## Before the yes

The first time, have the Mac's owner there: macOS will probably ask whether `generate_appcast` may use the key for updates. The password is that of the Mac, and **Always Allow** settles it.

1. The two rounds with a real agent, by `CLAUDE.md`. `ship.sh` doesn't run them.
2. The notes. Those from commit titles are only a start, so put your own into the draft: `gh release edit vVERSION --repo btran-developer/puddle --notes-file docs/notes/VERSION.md`. Commit that file before `ship.sh`, because a later commit stops the draft.
3. Open the draft's download once like anybody would, and take a screenshot.

## Once, before the first version

1. The repository in `DOWNLOADS` of `scripts/ship.conf` must be public. The script refuses before it does anything else.
2. `scripts/signing-setup.sh --new` makes the certificate. macOS asks whether `codesign` may use the key: the password is that of the Mac, and **Always Allow** settles it for later builds.
3. `scripts/ship.sh --make-key`, and its public half goes into `scripts/ship.conf`.
4. The backup, by the steps that `scripts/signing-setup.sh` prints: `update-key`, `puddle.keychain-db` and `password` in a password manager. One that can't hold files takes the text of the first and the last, and `puddle.keychain-db` goes to iCloud Drive. Then the folder goes to the Trash. Neither can be replaced for people who have Puddle:
   - without `update-key`, no copy can be updated again.
   - with another certificate, everyone has to allow their folders again. This one ends in December 2036.
5. `scripts/rehearse.sh` once more, because only with a certificate it can show that macOS takes the new version for the same app.

## On another Mac

Get the three files out of the password manager, into a folder of their own. One that was saved as text becomes a file again: one line, with nothing else in it.

1. `scripts/signing-setup.sh FOLDER/puddle.keychain-db`, which asks for what is in `password`.
2. `swift package resolve`, then `.build/artifacts/sparkle/Sparkle/bin/generate_keys --account puddle -f FOLDER/update-key`.
3. The folder goes to the Trash.

## How people get it

- **By download:** they open `Puddle.dmg`, and macOS makes them allow it once. `scripts/first-open.txt` is beside the app and says how.
- **By Homebrew:** `brew install --cask btran-developer/tap/puddle`. It takes off the mark that makes macOS stop the app, and says so.
  In a terminal Homebrew first asks whether to trust Puddle's entry. After a mere `brew tap`, the short name `puddle` is refused until somebody trusts it, so always give the full name.
- **Later versions:** Sparkle looks once a week. A new one goes in when Puddle quits, or at once with Restart Puddle in its window. Only a copy made by `ship.sh` knows where to look.

It runs on Macs with Apple silicon only.

## When the updater, the signing or Sparkle changed

`scripts/rehearse.sh` updates made-up old copies for real, from this Mac, asks one as with Check for Updates, and offers one an update from a stranger, which must be refused. For about three minutes there is a second frog in the menu bar.
