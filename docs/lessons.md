# Lessons

What went wrong or surprised somebody, why, and what to do instead. Mark a guess as a guess.

- **Recordings have a note of their own.** I looked only for `com.apple.metadata:kMDItemIsScreenCapture`, found none on 4 recordings, and concluded that macOS doesn't mark them.
  They have `kMDItemIsScreenRecording`. → List every attribute a file has before saying that something isn't there, and check for both.
- **Names of captures hold a narrow space** (U+202F) before AM and PM, and depend on the language. → Never recognise a capture by its name.
- **A capture comes late, and sometimes in pairs.** On macOS 26.7 a screenshot is saved about 6 seconds after it is taken, one file for each display, and a recording is still
  written for 2 seconds after it appears. → Wait until a file stays the same. (`waitsUntilAFileStopsChanging`)
- **Changing the save folder worked on macOS 26.7.3** for screenshots and recordings, though people report the opposite online. Command-Shift-5 also leaves `target` and `location-last` behind.
  → Puddle follows the setting and never changes it.
- **An agent's session on the Mac can't take screenshots.** It has no Screen Recording permission, and `screencapture` would ask for it.
  → Ask the person to press the keys, then look at names and attributes only.
- **A Mac can sleep for the whole week.** Counting from the arrival alone would clear everything at the next start, without the promised warning.
  → A capture goes a day after the warning at the earliest. (`aMacAsleepForWeeksStillWarnsADayAhead`)
- **A capture dragged back to the Desktop would be caught again,** because it is new and marked. → Puddle's own note stays on the file. (`whatWasDraggedOutIsNotCaughtAgain`)
- **The free initialiser of a public struct isn't public.** `Pond.Tended()` worked in the tests, which use `@testable`, and failed in the app. Linux never compiles the app, so nobody saw it there.
  → Write `public init` on every public struct that the app makes itself, and build on a Mac before calling something done.
- **A folder doesn't say when a file in it is marked.** An attribute added after the file arrived, or a file that grows, gives no event (tried with `FolderWatch`). Then a capture would wait
  for the next look, up to 15 minutes. Whether macOS ever marks one late is a guess. → Look once more 5 seconds after a change. A recording that is marked later than that still waits.
- **Sample pictures told a wrong story.** The welcome picture had captures in the puddle, every row said "now", and buttons looked grey because the window isn't in front.
  → Give samples real ages, show somebody new an empty puddle, and set `controlActiveState` to `.key`.
- **More pixels didn't make the pictures sharper.** `cacheDisplay` into a bitmap of twice the size only enlarges text that a window off screen already drew at 1x. → They stay at 1x.
- **The app's icon was a smudge of green in Finder's list,** though it looked right in large. The `.icns` was put together by hand, with its two smallest sizes as PNG (`icp4`, `icp5`), and macOS showed them in wrong colors.
  → Make it with `scripts/icon.sh`, and look at an icon in Finder's list, too, not only in large. (`check.sh` refuses those two kinds)
- **A detailed drawing says nothing at 16 pixels.** The frog's photo and arms ran into each other. → `PuddleSmall.svg` is only its face, for the two smallest sizes.
- **The broken icon looked right in every size when it was drawn with `NSImage`.** Only the system's icon service, which Finder uses, turned `icp4` and `icp5` into noise, and only for screens at 1x.
  → Look at an app's icon with `NSWorkspace.shared.icon(forFile:)`, at 1x and 2x, and give it a full path: with a relative one it answers with a blank page and no error.
- **macOS 26 puts some small icons on a grey plate and shrinks them.** At 16 points on a 2x screen it did so with a picture that fills its square, and not with one that has a margin (13/16 of the width).
  At 16 and 32 points on a 1x screen it was the other way around. Found by trying, the rule behind it is unknown. → Try a changed small picture in a built app, each size at both scales.
- **The app's self-check failed about one time in four,** with nothing wrong in the app. A stamp loses about a ten-millionth of a second when it is written as text, and the check asked at exactly 6 days.
  In use that only moves a warning to the next look. → Tests that ask at the exact second start from a whole one. Repeat a check that fails once before looking for the fault in the newest change.
- **Vision read a whole window upside down,** and found "daay" for "Keep", though the self-check with one large line passed. `automaticallyDetectsLanguage` was the cause: without it the same picture is read
  correctly, and setting the orientation didn't help. → Name the languages: the person's own and English. Try reading on a real window, such as `docs/pictures/list.png`, not only on a sample line.
- **Reading isn't exact.** It took "left" for "lett" in small text at 1x. → Never decide anything from words that were read. They only help somebody search.
- **A question that takes the keyboard can be answered by accident,** when somebody is typing and presses Return. → The first button, which Return presses, is always the one that changes nothing. (`AgentDesk.ask`)
- **An agent can run with another `TMPDIR`.** Then it and the app would look for each other in two places. → `Mailbox.standard` asks macOS for the folder instead of the environment.
- **Two copies of Puddle that run at once share everything:** the folder, the settings and the questions of agents. → Quit one before starting a test version.
- **Nobody could tell which Puddle was running.** A release and a test build can have the same version, icon and name, and the version stood nowhere. → The menu says it, with "Test Build" for everything that `ship.sh` didn't make, and `build.sh` writes the commit and the time into each app. (`Build`)
  A draft and the version published from it are the same file, so nothing in the app can tell those two apart.
- **A question inside a Swift task stops everything else.** `runModal` in a task holds the main queue: with one open, the main queue and other tasks got 0 of 20 turns, so Puddle would have caught nothing for up to
  2 minutes. Its buttons and the timer still work, which hides it. → Start it with `RunLoop.main.perform` and wait for the answer. (`AgentDesk.ask`)
- **An alert can be tried without showing it.** Give its window `alphaValue = 0` and the app the activation policy `.prohibited`. → Test questions like that, not on somebody's screen.
- **An agent was told that Puddle is closed while it was open,** because Puddle took no new request until its question about another agent was answered. → Take a request the moment it comes, and answer
  it when its turn comes. (`AgentDesk.answerAll`) Even then an allowed agent waited up to 2 minutes for a question that wasn't about it. → Only requests of the project in question wait. (`Desk`, and "while Puddle asks about another" in the self-check)
- **Agents waited 10 seconds for the newest capture** after many old ones had been moved in, because every request waited until all of them had been read. → Only a search waits for words. (`AgentCall.needsWords`)
- **A command that the open Puddle doesn't know got no answer for 250 seconds.** The app had been replaced while the old one still ran, so a newer `puddle` talked to an older app. → `Mailbox.take` answers what it can't read.
  Requests were also served by their random names, not by when they came.
- **A pull request on top of another merges into that one's branch, not into `main`.** After the first was merged, the next still pointed at its old branch. → Point the next one at `main` right away.
- **GitHub can call a stacked pull request conflicted when it isn't.** After the ones below it were merged, it said "dirty" while git merged `main` without a conflict. → Merge `main` into the branch and push.
- **What takes no time with 20 captures can take half a second with 5,000.** Every text was folded for the list each time it was drawn, also with nothing typed, every file on the Desktop was asked for its attributes, and known words were
  looked up in a list, once for each capture. → Try a change to looking, reading or searching with thousands, on a Mac: asking about files is 3 to 5 times slower there than on Linux.
- **An empty capture file made Puddle look every second, for good,** because it waited for the file to fill. → Waiting needs an end. (`Collector.patience`)
- **A `hashValue` of `Data` says nothing about whether two pictures are the same.** It covers only the first bytes, so a test found that the menu bar label never changed, though it did. → Compare the data itself,
  and doubt a test that gives the same answer for everything.
- **The menu bar label is drawn again after every look,** also when nothing in it changed. → `MenuBarFrog` keeps each icon it made. There are only seven.
- **A border after a frame surrounds the frame, not the picture.** In the report the last still had a large empty box beside it. → `.border` before `.frame`. Turn a new report into pictures and look at it:
  the check that its words are there passed all the time.
- **A long paragraph was cut inside a word,** because the report split it after 600 letters. Notes with short lines didn't show that. → Try a report with a long paragraph, a tall picture, a wide one and a broken one.
- **A very tall screenshot was 70 points wide in the report,** because each picture had to fit into 420 points of height, and no text in it could be read. → It is cut into parts, two to a page. (`Slices`)
  A larger limit in `Marks.small` goes with it, or the parts are only a blurred picture made wide.
- **The note field can be typed into without a window on the screen.** Put the view into an `NSWindow` whose `isKeyWindow` is true, make the field first responder, and give its editor one letter after another.
  → Look for the empty field by `isEmpty`: every text has the prefix "", so a test typed into the wrong note and blamed the app.
- **A test with a whole `AppState` that is turned on would move real captures,** because it looks where macOS saves them. → Compile it from copies whose save folder, mailbox and scratch folder are inside `dist`, with
  settings of their own.
- **One folder that couldn't be read cost all the words that were read in captures.** The list came back empty, and the reader took every capture for gone. Each part was right alone. Tried with `chmod 0` on `Kept`.
  → Forget something only after a look that saw everything. (`Keeper.Look.isWhole`, and "no words are forgotten" in the self-check)
- **A screenshot whose words couldn't be read once was never tried again,** because a failure was kept as a picture without words. It was meant to spare the Mac. → Tell "failed" from "found nothing", keep only
  the second, and try the first again after a minute, 10 minutes, and then every hour. (`Misses`) What an older Puddle kept as empty can't be told apart, and stays as it is.
- **The last half second of typing was lost at Quit,** because notes are saved by a task that waits for a pause, and no task runs any more once an app quits. `applicationShouldTerminate` with `terminateLater` was left out on purpose:
  an update can ask for the quit from inside the main queue, and then the answer might never come. That is a guess. → `AppState.saveBeforeQuitting` writes at once, without a task. New fields that save by themselves have to listen for `lastCall`.
- **No pin could be saved with Puddle's folder behind a link,** such as Pictures on another disk. `FileHold` answers with the real path, and `Pond.setPins` refuses what isn't below its root. The self-check showed it first, because macOS's
  temporary folder is a link, `/var` to `/private/var`, and at first only the check was changed. → A path that comes from macOS or an agent goes through `Pond.own`. `Sandbox` is behind that link on purpose now.
  When a check fails for a reason that a person's Mac could have, too, mend the app and not the check.
- **The keyboard didn't follow to a new pin** when the one before was still empty. Removing one field and adding another at the same moment left neither with the keyboard, and what was typed was lost.
  Why SwiftUI does that is a guess. → The empty pin goes to the new spot instead. (`PinBoard.add`)
- **`contentMinSize` did nothing** on a window that holds an `NSHostingView`: the view put its own there, 303 by 150, and with `sizingOptions = []` even 0 by 0. → Give the SwiftUI view a `.frame(minWidth:minHeight:)`.
- **Command-W did nothing in the pin window.** An app with only a `MenuBarExtra` gets the menus Edit, View, Window and Help, so Copy, Paste and Select All work, but no File menu with Close.
  → `PictureWindow` answers Command-W itself. A new window needs the same.
- **SwiftUI's taps and drags ignored the clicks of a hidden test,** though a `Button` took them. To SwiftUI they only brought the window to the front. → In the test app, replace the getters of `NSApp.isActive` and
  `NSApp.keyWindow`, call `becomeKey()` on the window, and send the clicks with `NSApp.sendEvent`. Keep the window at `alphaValue = 0` with `ignoresMouseEvents`. Try a plain `Color` with a tap first:
  when that hears nothing either, the test is wrong and not the app.
- **A sample window can't be made taller for its picture.** It keeps the height of its content, so two samples with different content never lined up for `--compare`. → Take two that differ only in color, such as light and dark.
- **Top alignment in a row did nothing,** because each picture filled the whole height and stood in the middle of it. → Give the alignment to the `.frame(maxHeight: .infinity)`, not only to the `HStack`.
- **The `puddle` command couldn't be pointed at a test copy,** and a real Puddle that is open would have answered it. → `scripts/build.sh --test`. Start it with `-allowedProjects '("/the/project")'`, so that no question
  comes up and nothing is written to its settings.
- **Each control in a hidden window wants its events in another way.** Taps want the mouse up sent with `NSApp.sendEvent`, and typing wants `window.sendEvent`. A `Slider` follows the mouse by itself, so its mouse up has to
  wait in the queue (`NSApp.postEvent`) before the mouse down is sent. Dragging its knob didn't work at all, only pressing on it. → Look for the fault in the test first.
- **A second attempt was compared with the first one,** because `puddle notes` gives an agent the path of the picture that was pinned last, which is its own attempt after "Not Yet". "Looks Right" would have kept
  the two attempts and let the original dry up. → `Pond.addFix` ties every attempt to the original. (`aSecondAttemptIsComparedWithTheOriginal`)
- **Tooltips that were there never showed.** `NSWindow` lets them show only while the app is active or `allowsToolTipsWhenApplicationIsInactive` is on, and that is off for a new `NSPanel`. → `TipsAlways` turns it on.
  In a hidden panel of an inactive app, AppKit made no tooltip without it and one for each icon with it. That the real menu bar window opens while Puddle is inactive is still a guess.
- **`.help` leaves no `toolTip` and no rect to find,** so a test that looked for those found nothing, though all of them worked, also on a `Menu`. SwiftUI answers for the point under the mouse. → Ask the view's
  `_dynamicToolTipManager` with `dynamicToolTipStringAtPoint:trackingRect:`, in a test only. Its `_canShowToolTip` is false until the mouse is over the view, so that alone proves nothing.
- **A tooltip can be tried without the mouse.** In a test app, replace `_currentLocalMousePoint` and `+[NSToolTipManager isCurrentMouseLocationAboveWindow:]`, send `mouseEntered:` with the manager's own tracking number, and
  replace the ordering methods of `NSToolTipPanel`, so that it is counted and never seen.
- **A tooltip answers only on the icon itself,** which is 7 by 10 points for the back arrow. → Give a small icon a larger frame and `.contentShape(.rect)` if people miss it.
- **An agent in a sandbox couldn't reach Puddle, even when it was allowed to write in the folder that the message names.** Writing with `.atomic` needs the temporary folder, too. → `Mailbox.write` makes its own part file in
  the same folder and renames it. Found by the first run of a real agent with a sandbox, not by any test. Whether a sandboxed agent may write in the real folder is up to its own settings.
- **The "Not Yet" round still passed 3 of 3 without the line about `puddle answer` in the agents' instructions,** because `puddle notes` already prints the note on the turned-down fix. So that round can't tell whether `answer` is
  explained well. It does fail when a second attempt isn't tied to the original. → Before you rely on a round, break the thing it should catch and see it fail.
- **An update would have left agents with the old instructions,** because Puddle wrote them only when somebody pressed the button, and the menu then offered that button again without a word on why.
  → `AgentSkill.refresh` renews its own file at the start, but only one that names this copy, or a build for trying things would take the agents away from the Puddle in daily use.
- **A capture that ran out of days and is put back with Finder's Put Back goes to the Trash again at the next look.** Its stamp with the used-up days was still on it. Seen in a unit test, not in Finder. → `Pond.clear` takes the days off before the file goes, because Puddle may not reach what is in the Trash, and gives them back when the Trash fails.
  What 0.1.1 or older cleared still has its old stamp, and can't be told from one that ran out while the Mac slept. (`onePutBackFromTheTrashGetsItsDaysAgain`)
- **A test of an agent failed though Puddle was fine:** the agent wasn't allowed ordinary commands, such as a search with a `$` in it, and nobody was there to be asked. It gave up in 1 of 3 runs. → Read the transcript
  before blaming the feature. The runner allows every command now and holds them in a sandbox instead.
- **A wait for "no test is running" never ended,** because `pgrep -f` also found shells that only had the words in their text, the waiting one's leftover included. → Look at the program at the start of the line in `ps -axo args=`.
- **An update could wait for weeks.** Sparkle puts a new version in when the app quits, and an app in the menu bar hardly ever does. → The window offers Restart Puddle once one is there. (`Updates.ready`)
- **Release notes from commit titles left nearly everything out:** the first version would have said only "let an agent in a sandbox reach Puddle", because most commits are older than the rule for their titles.
  → Write them by hand into the draft, in words a person would use. (`docs/release.md`)
- **Making a repository public shows more than its files.** The commits had a personal address and links to private threads, though no file did, and GitHub keeps the old commits of every pull request even after the history is rewritten.
  → Search commits, messages and pull requests, too. Publish a clean copy in a new repository, and keep the old one private. This repository's own `user.email` is GitHub's no-reply address.
- **An update can't be tried with an ordinary copy,** because that would look after the real captures. → `rehearse.sh` uses test copies, which take updates only from `localhost`.
- **The commands that make the keys left their owner confused.** Each named other files, one of them only as "FILE", and Sparkle's own tool adds advice for programmers. → When a person has to act, print numbered steps with every name and path filled in. (`signing-setup.sh`)
- **macOS asks again for the update key, for each of Sparkle's tools.** `generate_keys` made it and reads it freely, but `sign_update` waited without a word until its time limit. That a question on the screen was the reason is a guess.
  → Make the first release with its owner at the Mac: `generate_appcast` will probably ask, too, and **Always Allow** settles it. (`docs/release.md`)
- **A dry run of Homebrew made a good command look broken.** `brew install --dry-run` never adds a tap or trusts an entry, so it refused what the real command does after one question. So the README got two extra commands that nobody needs.
  → Try an install for real, as somebody new: in a Homebrew cloned into a scratch folder, with a home and `--appdir` of its own. Install only: `brew uninstall` and `reinstall` follow `uninstall quit:`, which may close the Puddle in daily use, as it goes by the identifier.
- **On Linux a moved file has a new creation date.** Foundation gives the time of the last change there, so a test that compared a pack before and after a move failed, although nothing was wrong.
  → Compare paths and words after a move, not dates. (`UndoingTests`)
- **Taking something back from the Trash isn't up to Puddle.** macOS may not let an app reach a file there, so an Undo that depends on it can fail just when somebody needs it.
  → What somebody throws away only looks gone for 10 seconds. It goes after that, or sooner with the next thing somebody does or when Puddle quits. If Puddle crashes in between, the capture stays. (`AppState.offer`, `finishUndoable`)
- **What came of a click was said in a window that had closed.** The menu bar's window goes when another one comes to the front, so "Saved" and "Both pictures are kept" were there only for somebody who opened it again. Read in the code, not seen on a screen.
  → Say what came of a click in the window it was made in. After a panel of macOS, use Finder or an alert. (`AppState.alert`, `CompareView.give`)
- **The next thing that went well wiped an error that nobody had read yet.** Each change set the one message to nothing at the end. A picture that should have shown both had no error in it.
  → Only the person takes an error away, or a newer message. (`AppState.tellProblem`)
- **Check for Updates shows an error in a draft,** because the feed is there only after publishing. → Say so when somebody is asked to try a draft.
- **Check for Updates seemed to do nothing in 0.1.0.** The log shows that it found 0.1.1 while another app stayed in front, so Sparkle's window most likely opened behind it. That is a guess from the log, not seen on a screen.
  → Puddle asks Sparkle to look without a window and answers in its own. (`Updates.answer`) `rehearse.sh` asks a copy, and fails if a window opens.
- **A check right after Puddle opens got no answer.** Sparkle is busy for a moment then, looking whether an update is half done, and tells nobody when it finds none. → `Updates.look` asks again once it is free.
- **"Your screen recording can't be saved" wasn't Puddle's.** In the log it came from macOS, at the recording after one whose preview had been dragged out of its corner. → Look in the log for who shows an error before changing Puddle.
- **The Mac check on GitHub can end without having run.** GitHub was short of Macs in late 2026, and cancelled the first one after 15 minutes: "The job was not acquired by Runner". That says nothing about the code.
  → Read the check's message before looking for a fault, then run that job again. The second try got a Mac at once and took under 3 minutes.
- **The times below the stills were hard to read in the light window.** `.secondary` is a see-through gray, and on `underPageBackgroundColor`, which is a middle gray there, little of it is left. In the dark window it looked fine.
  → Words on that background take the ordinary text color. Look at a new window in light and dark.
- **Going through the tabs blinked,** as Bill's recording showed. Frame by frame it was two things. Each tab had a height of its own, and macOS resizes the menu bar's window in steps: the old outline stayed behind, or a long list was cut off at first.
  And each row asked for its small picture anew, so all of them were gray for a moment. → The room below the tabs goes by everything there is (`ListRoom`), and `Thumbnail` keeps the pictures it made. `Puddle --tabs out.png` shows both faults, and the self-check looks for them.
  Whatever else changes the window's height, such as a notice or the Undo line, can still show that outline.
- **One still a second would have missed the blink.** It lasted a tenth of a second to half a second. → Go through every frame of a recording, and look at those that differ from the one before.
- **A build stopped without a word after "41 passed, 0 failed".** The self-check also counts how many checks there should be, so a new one fails the build until `passed ==` in `SelfCheck.run` has the new number. → Raise it with each new check, and look for "built" at the end, not for "0 failed".
- **A test that builds on a Mac can stop the build on Linux.** GitHub's Linux check gave up on `4 * 58 + 2 * 24 + 6` inside `#expect`: "unable to type-check this expression in reasonable time". → Compare with the finished number, or give the sum a name and a type first. And read GitHub's checks before saying that a pull request is ready.
