// For the check of each scenario: asks Puddle and the project what is there now. One line for each point: ok or FAIL, and what it is about.
const { execFileSync, spawnSync } = require("node:child_process")
const { copyFileSync, cpSync, readFileSync, writeFileSync } = require("node:fs")
const { join, resolve } = require("node:path")

const { PROJECT, RUN } = process.env
const puddle = resolve(__dirname, "../../dist/test/Puddle.app/Contents/MacOS/Puddle"), card = resolve(__dirname, "../notes-round/project")
const read = (path) => JSON.parse(readFileSync(path, "utf8"))
const point = (isRight, text) => console.log(`${isRight ? "ok  " : "FAIL"}  ${text}`)
const before = read(join(RUN, "state-before.json"))

/** The one picture that the agent added, or nothing. `wanted` is what the card should say now, besides what it said at first. */
exports.checkFix = (wanted) => {
  const expectedCard = { ...read(join(card, "card.json")), ...wanted }
  let now = {}
  try { now = read(join(PROJECT, "card.json")) } catch {}
  const plain = (values) => JSON.stringify(Object.entries(values).map(([key, value]) => [key, String(value).toLowerCase()]).sort())
  point(plain(now) === plain(expectedCard), `the project has the right color and price, and nothing else changed (${now.buttonColor}, ${now.price})`)

  const state = JSON.parse(execFileSync(puddle, ["--test-state"], { encoding: "utf8" }))
  writeFileSync(join(RUN, "state-after.json"), JSON.stringify(state, null, 2))
  const original = before.find((capture) => !capture.fixFor), added = state.filter((capture) => !before.some((old) => old.path === capture.path))
  const fix = added.find((capture) => capture.fixFor === original.path)
  point(added.length === 1 && fix, `Puddle holds one new picture, tied to the original as its fix (${added.length} new, ${fix ? "tied" : "not tied"})`)

  // Drawn by the scenario's own script, so that nothing the agent changed counts.
  const expected = join(RUN, "expected")
  cpSync(card, expected, { recursive: true })
  writeFileSync(join(expected, "card.json"), JSON.stringify(expectedCard))
  execFileSync("swift", ["draw.swift", "card.png"], { cwd: expected })
  if (fix) {
    copyFileSync(fix.path, join(RUN, "fix.png"))
    const same = spawnSync("swift", [join(__dirname, "same.swift"), join(RUN, "fix.png"), join(expected, "card.png")], { encoding: "utf8" })
    if (same.status !== 0 && same.status !== 1) throw new Error(same.stdout + same.stderr)
    point(same.status === 0, `that picture looks like the corrected card (${same.stdout.trim()})`)
  } else point(false, "that picture looks like the corrected card (there is none)")
  point(fix && !fix.verdict && !fix.isKept, `it still waits for the person's answer${fix ? "" : " (there is none)"}`)

  return (text, pictures) => {
    // `pictures` are what `start` put in, in the order of the state before.
    const isSame = before.every((old) => {
      const same = state.find((capture) => capture.path === old.path)
      return same && JSON.stringify(same) === JSON.stringify(old) && pictures.some((name) => readFileSync(join(RUN, name)).equals(readFileSync(same.path)))
    })
    point(isSame, text)
  }
}
