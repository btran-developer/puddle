# How Puddle should feel to use

Ten principles for everything a person sees or does in Puddle. They come from the [UX review of 0.3.0](https://claude.ai/artifact/HvDFBdLMupivsbVuECPyVp), which compared Puddle with Apple's Human Interface Guidelines, the accessibility rules in WCAG and common usability practice. Not everything in Puddle follows them yet: what doesn't is in the backlog.

A new feature follows them. When one can't, the pull request says which and why.

1. **Glance in the menu bar, work in a window.** The menu bar's window closes at the next click elsewhere, so nothing that takes more than a moment lives only there.
2. **Every change can be undone.** If one can't, Puddle asks first and says why. Asking is the exception, because people stop reading questions.
3. **Say what happened, where it happened.** Success is brief and leaves by itself. An error stays, looks different, and offers the next step.
4. **A mode is visible in the menu bar.** Whatever changes where new captures go shows without opening anything.
5. **The most urgent comes first.** What goes to the Trash next is on top, and one notice speaks at a time.
6. **No command lives only on a right-click, a double-click or a drag.** Each has a visible control too, and works from the keyboard and with VoiceOver.
7. **Readable at rest.** Text has a contrast of at least 4.5 to 1, icons 3 to 1, in light and in dark, also before the pointer is over them. Never color alone. Controls are 28 by 28 points, and never under 20 by 20.
8. **One name for one thing.** The button, the message, the manual and the menu use the same word.
9. **The frog says it, plain words explain it.** What the frog says is never the only place where something important stands.
10. **A good default first, a setting second.** A setting is for when people really differ, not for when we can't decide.

## Before a pull request that changes what people see

- Pictures of before and after, in light and in dark.
- Which of the ten it touches, if it bends one.
- Whether each new control has a name for VoiceOver and works without a mouse.
