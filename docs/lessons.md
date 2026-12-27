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
