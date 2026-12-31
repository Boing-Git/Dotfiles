export const meta = {
  name: 'ui-routine',
  description: 'Bug testing and optimizing for every UI element and feature: one agent per area finds and fixes, a second checks each fix',
  whenToUse: 'To test for bugs, to optimize, or both, over all of the dotfiles or only the areas or the feature named. Run it on a copy (args.dir), never on the files a live shell has loaded.',
  phases: [
    { title: 'Find and fix', detail: 'one agent per area, each in its own files' },
    { title: 'Check', detail: 'another agent tries to prove each change wrong, and takes back what is' },
  ],
}

// args, all optional but dir:
//   dir      the copy to work in (a git worktree): the agents edit it; you check, look at it running and commit
//   mode     "bugs", "optimize" or "both" (the default)
//   only     area names from the list below, e.g. ["spotlight", "settings-pages"]
//   feature  a feature in words, e.g. "the media player": one agent follows it through every file it is in
//   deadline when the finding stops, in seconds since 1970 (date +%s); the checking gets checkBy
const a = args || {}
if (!a.dir) throw new Error('args.dir is needed: a copy of the dotfiles (git worktree add --detach <dir> HEAD)')
const mode = a.mode || 'both'

// Every file of the UI is in exactly one area, so no two agents edit the same one.
const AREAS = {
  'dial-e': 'quickshell/*.qml and quickshell/*.js (that folder only, not below it)',
  'dial-e-controls': 'quickshell/controlcenter/',
  'dial-e-parts': 'quickshell/primitive/',
  'dial-e-lock-and-screenshot': 'quickshell/lock/ and quickshell/screenshot/',
  'puffy-panels': 'puffy/panels/, puffy/popups/ and puffy/shell.qml',
  'puffy-windows': 'puffy/windows/, puffy/LockScreen.qml and puffy/daemons/',
  'puffy-core': 'puffy/core/, puffy/theme/ and the other files directly in puffy/ (never puffy/theme/variables.js, which holds the user\'s settings)',
  'droplet-shell': 'droplet/shell.qml and droplet/Tree.qml',
  'droplet-parts': 'the other files in droplet/',
  'spotlight': 'spotlight/',
  'desktop': 'shared/desktop/',
  'settings-engine': 'shared/settings/: shell.qml, the *.js files, SettingsList.qml and every part the pages are made of',
  'settings-pages': 'shared/settings/: the files named *Page.qml, *Settings.qml and *Scene.qml',
  'guide-nixos-overview': 'shared/guide/, shared/nixos/ and shared/overview/',
  'shared-parts': 'the files directly in shared/, and shared/clipboard, emoji, lens, omniaction, screenshot, screentime, wallmaker',
  'hypr-and-scripts': 'hypr/ and scripts/ (not scripts/tests, scripts/install, scripts/omniformis)',
}

const BUGS = `BUGS. Look for what a user would hit:
- crashes and TypeErrors: something used that can be null or gone (no player, no song, no monitor, no network, an empty list), a signal handler or import that doesn't exist, an id out of scope
- states nobody drew: empty, loading, failed, very long names, one item, hundreds
- a control that does nothing, does it twice, or shows something else than what is so; a setting read in one place and ignored in another
- a window, timer, process or grab left behind when it closes; a race between two processes; one Process asked to run while it runs
- keys: something the mouse can do and the keyboard can't; focus lost
- text or pictures cut off, overlapping or jumping; binding loops; a binding broken by an assignment
- shell scripts: unquoted names, a missing tool, what happens when it is stopped halfway`
const FAST = `SPEED. Look for work done when nobody sees it or done more often than needed:
- timers, animations, cava, polling processes and captures that run while hidden, locked, in game mode or with reduced motion
- layer.enabled, MultiEffect, blur and ShaderEffectSource that stay live (or full size) for something still or not visible
- pictures read without sourceSize or not asynchronous; big Loaders and Repeaters built before they are opened
- bindings and JS that recompute a whole list for a small change; the same file parsed or process started again and again
- scripts: a process per item in a loop where one would do
Only change what makes a measurable difference on a path that runs often or while idle; what it looks like and how it moves stays exactly the same.`

const RULES = `Work in ${a.dir} only, with absolute paths (a copy of the dotfiles: Quickshell/QML shells on Hyprland). It is not the live desktop: never touch /home/boing/Dotfiles, never start, stop or message any shell, never commit, no scripts/check (the caller runs it once for all).
Rules of this code: every NumberAnimation and ColorAnimation needs a bezier curve; no property named "on" + a capital; no new inline "component X:"; text is SmoothText / SmoothInput, icons SymbolIcon; no new settings, no new features, no change of look; a comment sits directly above what it explains, with one blank line above it, plain words; a file in shared/ is used by every shell. Many odd-looking lines are there for a reason written beside them: read the comment first. Links (many files in a shell's folder are links into shared/) belong to the area of the file they point to: leave them.
Fix only what you can prove from the code, the smallest way that fully works, and check every caller first. A few sure fixes are worth more than many maybes: no style changes, no refactoring, no renaming. After an edit run: qmllint FILE 2>&1 | grep -iE "syntax|expected token" (or node --check, python3 -m py_compile, bash -n, luac -p). What you suspect but can't prove goes in "unsure".`

const FOUND = {
  type: 'object', required: ['fixed', 'unsure', 'read'],
  properties: {
    fixed: { type: 'array', items: { type: 'object', required: ['file', 'line', 'kind', 'problem', 'change'],
      properties: { file: { type: 'string' }, line: { type: 'integer' }, kind: { enum: ['bug', 'speed'] },
        problem: { type: 'string', description: 'what happened, when, in one plain sentence' }, change: { type: 'string' } } } },
    unsure: { type: 'array', items: { type: 'string' } },
    read: { type: 'string', description: 'which files were read whole, which partly, which not at all' },
  },
}
const CHECKED = {
  type: 'object', required: ['kept', 'takenBack'],
  properties: {
    kept: { type: 'array', items: { type: 'string', description: 'file:line, short' } },
    takenBack: { type: 'array', items: { type: 'string', description: 'file:line and why it was wrong' } },
  },
}

const names = a.feature ? ['feature'] : Object.keys(AREAS).filter(n => !a.only || a.only.includes(n))
if (!names.length) throw new Error('no such area; there are: ' + Object.keys(AREAS).join(', '))
const until = t => t ? `\nTIME: stop looking and answer before ${t} (check with date +%s every few calls). Read big files in large pieces and several at once; an answer that is late is lost, so fix as you go.` : ''
const what = n => n === 'feature' ? `this feature, through every file it is in: ${a.feature}` : `the area "${n}": ${AREAS[n]}. Edit no file outside it.`

const results = await pipeline(names,
  n => agent(`Test and improve ${what(n)}\n\n${mode !== 'optimize' ? BUGS + '\n\n' : ''}${mode !== 'bugs' ? FAST + '\n\n' : ''}${RULES}${until(a.deadline)}`,
    { label: n, phase: 'Find and fix', schema: FOUND }),
  (found, n) => {
    if (!found) return { area: n, failed: true }
    if (!found.fixed.length) return { area: n, ...found, kept: [], takenBack: [] }
    const files = [...new Set(found.fixed.map(f => f.file))]
    return agent(`Another agent changed these files in ${a.dir}: ${files.join(' ')}\nSee it with: git -C ${a.dir} diff -- <files>. It says:\n${JSON.stringify(found.fixed)}\n\nTry to prove each change wrong: is the problem real, does the change fix it, does it break a caller, another shell, the look or the motion? Judge from the code round it and its callers. Where one is wrong or you can't be sure it is right, take that change back by editing the file (only that change; the others stay). Add nothing of your own.\n\n${RULES}${until(a.checkBy)}`,
      { label: `check ${n}`, phase: 'Check', schema: CHECKED })
      .then(c => ({ area: n, ...found, ...(c || { unchecked: true }) }))
  })
const done = results.filter(Boolean)
const missing = names.filter(n => !done.some(r => r.area === n && !r.failed))
if (missing.length) log('not finished: ' + missing.join(', '))
return { missing, results: done }
