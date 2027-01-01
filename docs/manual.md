# Puddle's manual

For people, and for agents that answer questions about Puddle. Words in **bold** are buttons and names that you see in Puddle.

Rather ask than read? Choose **Tell Your Agents About Puddle** once, in the menu under **Agents**. From its next session on, ask your agent things like "Can Puddle turn a recording into a bug report?" or
"I keep losing screenshots I need next month, what do I do?" It looks the answer up here, in the manual of the version you have.

## The short version

Puddle is a Mac app in the menu bar, with a frog as its icon. It picks up the screenshots and recordings that you make with macOS's own keys, and clears the ones that you don't keep. Click the frog to open its window.

- New captures move out of the Desktop into the puddle, a few seconds after you made them.
- After 7 days in the puddle a capture goes to the Trash, with a day's warning.
- What you keep, or put into a pack, stays until you throw it away.

"Capture" means a screenshot or a screen recording.

## Which part is for what

| You want to | Use |
| --- | --- |
| Clear the Desktop without thinking about it | nothing, Puddle does it once it is on |
| Hold on to one capture | **Keep** |
| Find a screenshot by something that was on it | the search field |
| Tell a colleague or an agent what is wrong in a picture | **Pin Notes…** |
| Gather everything about one bug or job | a pack |
| Send a bug report | a pack, then **Copy Report** |
| Show in a bug report what happened in a recording | **Turn into Stills…** |
| Give an agent the whole story | a pack, then **Copy for an Agent** |
| Have an agent look at your last screenshot | ask it, once it knows about Puddle |
| Check an agent's fix against what you had | **Compare** |

## Install and start

Needs macOS 26 or later and a Mac with Apple silicon (M1 or newer). Free, with no account.

1. In Terminal: `brew install --cask btran-developer/tap/puddle`. Or download `Puddle.dmg` from https://github.com/btran-developer/puddle/releases/latest and drag Puddle onto Applications.
   Homebrew asks once whether you trust it: press y.
2. Open Puddle. After a download, macOS stops it the first time: open System Settings, then Privacy & Security, and click Open Anyway beside Puddle.
3. Puddle's window opens by itself this first time. Press **Start Catching**. From then on, click the frog in the menu bar to see it. macOS may ask whether Puddle may read your Desktop. Allow it, or nothing can be picked up.
4. Leave **Open at Login** on there, or Puddle catches nothing after a restart until you open it. You can change that later in the menu. That menu is the circle with three dots at the bottom right of the window. "The menu" below always means this one.

What was on the Desktop before stays there. Puddle says how many older captures it sees, and **Move into Puddle** brings them in, with 7 full days each.

## Taking captures

Use the keys that you always use: Command-Shift-3 for the screen, Command-Shift-4 for a part or a window, Command-Shift-5 for recordings and options. Puddle has no keys of its own.

- It looks where macOS saves captures. If you choose another folder with Command-Shift-5, Puddle follows.
- It moves only what macOS marks as a screenshot or a recording. Other files on the Desktop are never touched.
- Pictures from other tools, such as CleanShot or Shottr, are most likely not picked up. You can drag them into `Pictures/Puddle/Captures` or `Kept` yourself.
- A screenshot that you copy instead of saving, with Control held down, makes no file, so Puddle doesn't see it.

To take a break, choose **Pause Catching** in the menu. New captures then stay where macOS saves them, and those already in the puddle still go after their 7 days. **Resume Catching** goes on. What you made meanwhile counts as older, and waits for **Move into Puddle**.

## The window

At the top is the pond: the more captures, the more water. The number beside the frog in the menu bar says how many have a day left.
A sign beside the frog says that new captures don't go into the puddle as usual:

- Two bars: Puddle is paused.
- A triangle: macOS doesn't let Puddle read the folder. Open the window and press **Open Settings**.
- A tray with an arrow: new captures go into a pack until you press **Finish**.

Below are three lists: **In the puddle**, **Kept** and **Packs**.

On a capture:

- Double-click opens it. Drag it into another app, such as a mail or a chat.
- The two sheets copy it, to paste as a picture or a file. The row says "Copied" for a moment. The map pin opens **Pin Notes…** on a screenshot, and the film opens **Turn into Stills…** on a recording.
- **Keep** moves it to **Kept**.
- Right-click for everything else: **Open**, **Copy**, **Show in Finder**, **Add to Pack**, **Put Back in the Puddle**, **Move to Trash**.

A message with a triangle and a colored border is about something that went wrong. It stays until you press **OK**, or until what it is about is mended. Other messages go by themselves.

After you keep, move or throw away something, press **Undo** at the bottom of the window, or Command-Z, to take it back. You have 10 seconds, until you do the next thing or quit Puddle. A capture gets back the days it had.

**Open Folder** shows Puddle's folder in Finder.

macOS hides icons in the menu bar when there is little room, such as beside the notch. To get to Puddle without the frog, open it again from Applications or Spotlight while it runs: the same content comes up in a window of its own.

## Keeping and clearing

- A capture has 7 days from when it came into the puddle. The list shows how many are left.
- A day before, a notification says which one goes. Hold the pointer over it and press **Keep**, or **Keep All** when there are several. Click the notification itself to see them in Puddle's window, where they come first. Without that warning nothing goes, even if the Mac slept all week.
- After that it goes to the Trash. Puddle never deletes anything for good and never empties the Trash.
- **Keep** stops the clock. **Put Back in the Puddle** starts it again, with 7 full days.

What you throw away yourself disappears from the list at once and reaches the Trash when its 10 seconds are over, or sooner when you do the next thing or quit Puddle. Until then, **Undo** brings it back.
To get something back from the Trash, right-click it there and choose Put Back. What came from the puddle returns there with 7 full days. To have it stay for good, press **Keep** then, or drag it from the Trash into `Pictures/Puddle/Kept`.
One that Puddle 0.1.1 or older cleared still has its days used up, so Put Back sends it to the Trash again: drag that one into `Kept`.

The 7 days are the same for everybody and can't be changed.

## Finding a capture

Type into **Search names and the text inside**. All the words have to be there, in any order. Capitals and accents don't matter.

- Screenshots are found by their name and by the words in the picture. Your Mac reads those by itself, and nothing is sent anywhere.
- Recordings are found only by their name.
- Small text is sometimes misread. If a word finds nothing, try another one from the same picture.
- The search covers the list that is open, and says when the others have something. **Packs** also looks through your notes.

## Pinning notes to a screenshot

1. Click the map pin on a screenshot, or right-click and choose **Pin Notes…**.
2. Click a spot in the picture and write what is wrong there. Each note gets a number. Drag a number to move it, up to 50 on one picture.
3. **Copy for an Agent**, and paste. Or tell an agent that knows Puddle: "Fix my notes in Puddle and show me the result."

Notes save as you type and stay with the file. If you remove one by mistake, press **Undo** before you close its window. The picture itself isn't changed. Recordings can't have pins. In a pack's report the numbers are drawn into the picture.

## A recording as stills

A bug report often takes only pictures, and an agent can't watch a movie. So Puddle makes one still for each time the screen really changed, with the time below it.

1. Click the film on a recording, or right-click and choose **Turn into Stills…**. A long recording can take a while.
2. Click a still to leave it out, and again to take it. You can also drag one into another app.
3. **Copy Pictures**, and paste into a bug report, a message or a folder. Or **Copy for an Agent** copies the paths and times as text, for an agent on this Mac.

- There are 12 stills at most. With more changes than that, Puddle takes the largest.
- Puddle looks twice a second into a recording of up to a minute, and less often into a longer one. What showed only between two looks is missing.
- A pointer that moves or a cursor that blinks doesn't count as a change.
- The stills are temporary and go when their recording goes, so paste them somewhere to have them for longer. The recording stays as it is.
- In a pack's report, the up to 6 stills are the ones that look most different from each other.

## Packs: everything about one job

A pack gathers captures and notes about one thing, such as a bug, in the order they were made. Nothing in a pack runs out of days.

1. Under **Packs**, type a name and press **Start**. From now on, every new capture goes into this pack.
2. Take screenshots and recordings. Write what each one shows beside it, and use **Add a note** for anything else, such as the steps.
3. Press **Finish**. New captures go into the puddle again.
4. Hand it over:
   - **Copy Report** copies a PDF to paste into a mail or a chat. Up to 6 stills stand in for each recording.
   - **Save Report…**, on a right-click or under the three dots of the pack, saves the same PDF as a file and shows it in Finder.
   - To send the recordings themselves, too, choose **Show in Finder** on a right-click on the pack, and compress that folder there. Add the saved PDF to it first if you want both.
   - **Copy for an Agent** copies the notes and the paths of the pictures as text. The agent has to be on this Mac to open them.

More:

- A very tall screenshot, such as a whole web page, is cut into parts below each other in the PDF, so that its text can be read. Each part begins a little before the last one ends.
- **Collect Here** goes on with an older pack. One pack collects at a time.
- **Add to Pack**, on a right-click, puts in a capture that you already have. **Put Back in the Puddle** takes one out.
- **Move Pack to Trash** throws away the pack with everything in it.
- A pack is an ordinary folder, and its notes are text files. Any other file that you put there, such as a log, is listed but not put into the PDF.

## Before and after

When an agent fixed what you pinned, it can put a picture of the result beside yours. Puddle then says that an agent has a fix.

1. Press **Compare**. Drag over the picture to see one and the other. Two pictures of different shapes are shown side by side.
2. **Looks Right** keeps both, and the window says so before it closes. **Not Yet** opens the new picture, so that you can pin what is still wrong.

## Working with agents

Set it up once: the menu, **Agents**, **Tell Your Agents About Puddle**. That puts one file with instructions into your home folder, for Claude Code and for other agents that read `~/.agents/skills`. **Remove Puddle from Your Agents** takes it away.

Then ask in your own words:

- "Look at my last screenshot."
- "Find the screenshot with the payment error."
- "What goes wrong in my last recording?"
- "Fix my notes in Puddle and show me the result."
- "Write a bug report from my pack."
- "Can Puddle do this?", or "How do I do that with Puddle?"

The first time an agent in a project wants your captures, Puddle asks. The question goes away after 2 minutes, and that counts as no. After a no, Puddle doesn't ask again for 10 minutes. Take a yes back with **Stop Allowing**, in the menu under **Agents**.
Questions about Puddle itself need no permission, because the manual holds nothing of yours.

An agent can see captures, packs and notes, put in copies of pictures and recordings, and show a fix. It can't keep, clear or put back a capture, start or finish a pack, or answer for you.
This guides agents that behave. It is no lock: an agent that may read your files could open the folder itself.

What the agent runs is `puddle`, a small program inside the app at `Puddle.app/Contents/Helpers/puddle`. It isn't in your Terminal's path. Except for the manual, it needs Puddle to be open.

| Command | What it does |
| --- | --- |
| `puddle manual` | prints this manual |
| `puddle latest [--screenshot \| --recording]` | prints the path of the newest capture |
| `puddle find <words>` | prints the captures that have all these words, newest first, 20 at most |
| `puddle add <file>` | puts in a copy of a picture or recording |
| `puddle add <file> --pack [--note <words>]` | puts it into the pack that is collecting now |
| `puddle add <file> --after <picture> [--note <words>]` | puts a picture of the fix beside a picture in Puddle |
| `puddle pack [<words>]` | prints a pack as text |
| `puddle stills [<words> \| <path>]` | prints a still for each time the screen changed in a recording: the newest, the one at that path, or the one with these words in its name |
| `puddle notes [<words>]` | prints what you pinned to a picture |
| `puddle answer [<words>]` | prints what you said about a fix |

An agent that can't run commands on your Mac, such as one in a browser, can't reach your captures. Give it a picture or a PDF yourself.
It can still answer questions about Puddle if you give it this page: https://raw.githubusercontent.com/btran-developer/puddle/main/docs/manual.md

## Where things are

| What | Where |
| --- | --- |
| Captures with days left | `Pictures/Puddle/Captures` |
| Kept ones | `Pictures/Puddle/Kept` |
| Packs, one folder each | `Pictures/Puddle/Packs` |

You may move, rename and drag these files in Finder or any other app, and Puddle goes by where they are. Dragging one into `Kept` is the same as **Keep**.

## Privacy, updates and removing Puddle

- Your captures never leave your Mac by Puddle's doing. There is no account and no cloud.
- Puddle goes on the internet for one thing: once a week it looks for a new version, and tells nothing about you. Switch it off with **Keep Puddle Up to Date** in the menu, or look at once with **Check for Updates…**.
- A new version goes in when Puddle quits, or at once with **Restart Puddle**.
- **About Puddle**, in the menu, says which version you have, such as 0.4.0. "Test Build" behind it means that somebody made this copy to try something, so it never gets updates. Choose it to see when and from which commit it was made, and which folder it was opened from.
- **Read the Manual**, in the menu, opens this page in your browser.
- To remove Puddle, first choose **Remove Puddle from Your Agents** if you told them. Then **Quit Puddle** and move it from Applications to the Trash. Your captures stay in `Pictures/Puddle`.

## When something isn't right

| What you see | What to do |
| --- | --- |
| New captures stay on the Desktop | Look whether Puddle is open, and not paused, which shows as two bars beside the frog. If its window says that macOS doesn't let it read the folder, press **Open Settings** and allow it there |
| A capture isn't in the puddle | Look for the tray beside the frog: it has gone into the pack that is collecting. Press **Finish** when you are done with a pack |
| Older captures stay on the Desktop | Press **Move into Puddle** |
| The frog isn't in the menu bar | Open Puddle from Applications. If it was running, its window comes up. If it wasn't, the frog comes back |
| You don't know which version is running | Open the menu. **About Puddle** has the number, and says so if it is a test build |
| No warning a day before | Allow notifications for Puddle in System Settings. The window says the same |
| The agent says that Puddle isn't open | Open Puddle, then ask again |
| The agent says that it wasn't allowed | Wait 10 minutes, ask again, and allow it in Puddle's question |
| The agent knows nothing about Puddle | Choose **Tell Your Agents About Puddle**, then start a new session with the agent |

## What Puddle doesn't do

Not in this version, so don't look for it:

- take captures itself, or have keyboard shortcuts of its own
- draw arrows, crop, blur or edit pictures. Pinned notes with numbers are what it has
- trim or play recordings, or search inside them. They open in your usual player. Stills are what it makes from them
- change the 7 days, or set other days for one capture. **Keep** it instead
- tidy other files on the Desktop, or watch more than one folder
- upload, share by link, or sync between Macs
- connect to agents by MCP. They need to be able to run a command
- run on Windows, Linux, a Mac with an Intel chip, or macOS before 26

Something missing? Say so at https://github.com/btran-developer/puddle/issues.
