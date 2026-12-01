// Turns what the app sends (types.ts) into what the screen parts draw (parts/types.ts).
import type { Crop, Item, ItemState, Project, RecordingView, RouteHow, SetupRow, WakeNote, WakeSettingsView } from './parts/types'
import type { BridgeItem, BridgeProject, BridgeQuestion, BridgeSession, BridgeSessionPoint, BridgeSetupRow, BridgeWake, BridgeWakeSettings } from './types'

const routeWords: RouteHow[] = ['said', 'screen', 'followup', 'only', 'picked']

/** "now", "4 min ago", "2 hours ago", "yesterday", "3 days ago". An item with no date says "earlier". */
export function ageText(at: string | undefined, now: Date): string {
  if (at === undefined) return 'earlier'
  const then = new Date(at).getTime()
  if (Number.isNaN(then)) return 'earlier'
  const minutes = Math.max(0, Math.floor((now.getTime() - then) / 60000))
  if (minutes < 1) return 'now'
  if (minutes < 60) return `${minutes} min ago`
  const hours = Math.floor(minutes / 60)
  if (hours < 24) return `${hours} ${hours === 1 ? 'hour' : 'hours'} ago`
  const days = Math.floor(hours / 24)
  return days === 1 ? 'yesterday' : `${days} days ago`
}

/** The words the user said, with [n] where the cursor was: the first line of the body (Said (0:01 to 0:09): "..."). */
export function markedSaid(item: BridgeItem): string {
  const firstLine = item.body.split('\n')[0] ?? ''
  const match = /^Said \([^)]*\): "(.*)"$/.exec(firstLine)
  if (match !== null) return match[1] ?? ''
  return item.said ?? ''
}

/** Every "Pointed at" line that has a crop, in order: its number and a short caption. */
export function pointLines(body: string): { number: number; caption: string }[] {
  const lines: { number: number; caption: string }[] = []
  for (const line of body.split('\n')) {
    const match = /^- \[(\d+)\] (.*?)(?:; crop `[^`]*`)?$/.exec(line)
    if (match === null || !line.includes('; crop `')) continue
    lines.push({ number: Number(match[1]), caption: match[2] ?? '' })
  }
  return lines
}

function countPoints(body: string): number {
  return body.split('\n').filter((line) => /^- \[\d+\] /.test(line)).length
}

function cropsFor(item: BridgeItem): Crop[] {
  const lines = pointLines(item.body)
  return item.crops.map((_path, index) => {
    const line = lines[index]
    const crop: Crop = { number: line?.number ?? index + 1, caption: line?.caption ?? `Point ${index + 1}` }
    const url = item.cropURLs[index]
    if (url !== undefined) crop.url = url
    return crop
  })
}

/** For each question, the in-progress item of its project that the agent is working on (by name when known). */
export function matchQuestions(items: BridgeItem[], questions: BridgeQuestion[]): Map<string, BridgeQuestion> {
  const matched = new Map<string, BridgeQuestion>()
  for (const question of questions) {
    const candidates = items.filter((item) => item.status === 'in_progress' && item.project === question.project && !matched.has(item.id))
    const best = candidates.find((item) => item.by === question.agent) ?? candidates[0]
    if (best !== undefined) matched.set(best.id, question)
  }
  return matched
}

/** The app's guess for a not-sent item as a project id (the folder path). It sends the path or only the name; without either there is no guess. */
function suggestedProjectId(item: BridgeItem, projects: Project[]): string | undefined {
  if (item.suggested !== undefined && item.suggested !== '') return item.suggested
  if (item.suggestedName === undefined || item.suggestedName === '') return undefined
  return projects.find((project) => project.name === item.suggestedName)?.id
}

/** What the wake did, as the note next to "Sent to X". Nothing is shown for a result the page does not know. */
export function toWakeNote(wake: BridgeWake | undefined, showApps = false): WakeNote | undefined {
  if (wake === undefined) return undefined
  if (wake.result === 'sent') {
    if (wake.name === undefined) return { kind: 'woke' }
    return showApps && wake.app !== undefined ? { kind: 'woke', name: wake.name, app: wake.app } : { kind: 'woke', name: wake.name }
  }
  if (wake.result === 'listening') return { kind: 'busy' }
  if (wake.result.startsWith('claude code too old')) return { kind: 'too-old' }
  if (wake.result === 'no owner' || wake.result.startsWith('failed')) return { kind: 'no-session' }
  return undefined
}

const permissionRows: Record<string, string> = {
  microphone: 'Microphone',
  screenRecording: 'Screen recording',
  accessibility: 'Accessibility',
  speechRecognition: 'Speech recognition',
}

/** A permission row with a line under its name (the others have none). */
const permissionDescriptions: Record<string, string> = { speechRecognition: 'Lets Pointroo turn what you say into text on this Mac.' }

/** The speech row on macOS 14 and 15 when there is no on-device speech for the language (detail "unavailable"). */
export const speechUnavailableWords = 'No on-device speech for your language. Turn on Dictation in System Settings, Keyboard, then Retry.'

/** The Setup rows from the app as the checklist draws them. The words live here; the app only says what is done. */
export function toSetupRows(rows: BridgeSetupRow[]): SetupRow[] {
  const result: SetupRow[] = []
  for (const row of rows) {
    const done = row.state === 'done'
    const permission = permissionRows[row.id]
    if (permission !== undefined) {
      const line = permissionDescriptions[row.id]
      const described = line === undefined ? {} : { description: line }
      if (done) result.push({ id: row.id, label: permission, ...described, state: 'done', doneLabel: 'Allowed' })
      else if (row.detail === 'denied') result.push({ id: row.id, label: permission, description: 'You said no before. Turn it on in System Settings.', state: 'todo', actionLabel: 'Open System Settings' })
      else result.push({ id: row.id, label: permission, ...described, state: 'todo', actionLabel: 'Allow' })
      continue
    }
    switch (row.id) {
      case 'applications':
        result.push(done ? { id: row.id, label: 'Pointroo is in Applications', state: 'done', doneLabel: 'Yes' } : { id: row.id, label: 'Pointroo is in Applications', state: 'todo', actionLabel: 'Move to Applications' })
        break
      case 'claudeCode':
        result.push(
          done
            ? { id: row.id, label: 'Claude Code', description: 'Pointroo found it on this Mac.', state: 'done', doneLabel: 'Found' }
            : { id: row.id, label: 'Claude Code', description: 'Not found.', state: 'todo', actionLabel: 'Install Claude Code' },
        )
        break
      case 'tool':
        result.push(
          done
            ? { id: row.id, label: 'Pointroo tool in Claude Code', state: 'done', doneLabel: 'Added' }
            : { id: row.id, label: 'Pointroo tool in Claude Code', state: 'todo', actionLabel: 'Connect', note: 'Restart open Claude sessions to see it.' },
        )
        break
      case 'stopHook':
        result.push(
          done
            ? { id: row.id, label: 'Stop hook', description: 'Tells Pointroo when Claude is done.', state: 'done', doneLabel: 'Added' }
            : { id: row.id, label: 'Stop hook', description: 'Tells Pointroo when Claude is done.', state: 'todo', actionLabel: 'Add' },
        )
        break
      case 'speech':
        if (done) result.push({ id: row.id, label: 'Speech model', state: 'done', doneLabel: 'Ready' })
        else if (row.state === 'busy') result.push({ id: row.id, label: 'Speech model', state: 'busy', busyLabel: row.detail === 'older' ? 'Checking...' : 'Downloading...' })
        else if (row.detail === 'unavailable') result.push({ id: row.id, label: 'Speech model', description: speechUnavailableWords, state: 'todo', actionLabel: 'Retry' })
        else result.push({ id: row.id, label: 'Speech model', description: 'The download did not finish.', state: 'todo', actionLabel: 'Retry' })
        break
      case 'wake':
        result.push(
          done
            ? { id: row.id, label: 'Claude Code is new enough to wake', description: 'Version 2.1.224 or newer.', state: 'done', doneLabel: 'Yes' }
            : { id: row.id, label: 'Claude Code is new enough to wake', state: 'todo', actionLabel: 'Update Claude Code for auto-wake' },
        )
        break
    }
  }
  return result
}

const sessionNameLimit = 18

/**
 * A plain-text label for a session and its app: "Pointroo · Claude Account 2". Only the session name is shortened (18 characters at
 * most, the three dots included), so the app is always whole. Without an app the name is returned as it is.
 */
export function sessionLabel(name: string, app?: string): string {
  if (app === undefined) return name
  const shortName = name.length <= sessionNameLimit ? name : `${name.slice(0, sessionNameLimit - 1).trimEnd()}…`
  return `${shortName} · ${app}`
}

/** The Wake group: every project with its owner, the open sessions to pick from, and the last wake as one quiet line. App names show only when `showApps` is true. */
export function toWakeSettings(wake: BridgeWakeSettings, now: Date): WakeSettingsView {
  const showApps = wake.showApps === true
  const view: WakeSettingsView = {
    enabled: wake.enabled,
    owners: wake.owners.map((entry) => ({ projectId: entry.project, name: entry.project, owner: entry.owner })),
    sessions: wake.sessions.map((session) => ({ value: session.id, label: showApps ? sessionLabel(session.name, session.app) : session.name })),
  }
  if (wake.last !== undefined) {
    const who = wake.last.name === undefined ? 'a session' : showApps ? sessionLabel(wake.last.name, wake.last.app) : wake.last.name
    view.lastWake = `Last: woke ${who} for ${wake.last.project}, ${ageText(wake.last.at, now)}`
  }
  return view
}

/** `showApps` is wake.get's flag: with it the wake note also carries the app the session runs in. */
export function toViewItem(item: BridgeItem, question: BridgeQuestion | undefined, now: Date, projects: Project[] = [], showApps = false): Item {
  let state: ItemState
  if (item.status === 'done') state = item.by === undefined ? 'done-by-you' : 'done'
  else if (item.status === 'in_progress') state = question === undefined ? 'working' : 'asks'
  else state = item.project === undefined ? 'not-sent' : 'waiting'

  const crops = cropsFor(item)
  // A done item shows when it was finished; the others show when they were recorded.
  const when = item.status === 'done' ? (item.doneAt ?? item.at) : item.at
  const how = routeWords.find((word) => word === item.routeHow) ?? 'none'
  const result: Item = {
    id: item.id,
    project: item.project ?? null,
    state,
    title: item.title,
    said: item.said ?? '',
    points: Math.max(countPoints(item.body), crops.length),
    age: ageText(when, now),
    how,
    crops,
  }
  const marked = markedSaid(item)
  if (item.said !== undefined && marked !== '') result.said = marked
  if (when !== undefined) result.atText = new Date(when).toLocaleString()
  if (item.session !== '') result.session = item.session
  if (item.by !== undefined) result.agent = item.by
  if (item.note !== undefined) result.note = item.note
  if (item.afterURL !== undefined) result.afterUrl = item.afterURL
  const suggested = state === 'not-sent' ? suggestedProjectId(item, projects) : undefined
  if (suggested !== undefined) result.suggested = suggested
  if (question !== undefined) result.question = { id: question.id, text: question.text, choices: question.choices }
  const wake = toWakeNote(item.wake, showApps)
  if (wake !== undefined) result.wake = wake
  return result
}

/** A project's id is its folder path. The list order from the app is kept: live projects first, then the rest. */
export function toViewProjects(projects: BridgeProject[]): Project[] {
  const hasLastUsed = projects.some((project) => project.lastUsed !== undefined)
  // With lastUsed from the app, rank 1 is the project used most recently (absent or unreadable date: never used, last).
  // Without it on any project, the app's order is kept.
  const ranked = hasLastUsed
    ? projects
        .map((project, index) => {
          const time = project.lastUsed === undefined ? Number.NaN : Date.parse(project.lastUsed)
          return { index, lastUsed: Number.isNaN(time) ? Number.NEGATIVE_INFINITY : time }
        })
        .sort((first, second) => second.lastUsed - first.lastUsed || first.index - second.index)
    : []
  return projects.map((project, index) => ({
    id: project.path,
    name: project.name,
    count: project.open + project.inProgress,
    listening: project.live,
    sessionOpen: project.sessionOpen,
    folder: project.path,
    recentRank: hasLastUsed ? ranked.findIndex((entry) => entry.index === index) + 1 : index + 1,
  }))
}

/** One point as a line: "app - window - element". With none of those, the address; with nothing, "A point". */
function pointText(point: BridgeSessionPoint): string {
  const parts = [point.app, point.window, point.element].filter((part): part is string => part !== undefined && part !== '')
  if (parts.length > 0) return parts.join(' - ')
  return point.url !== undefined && point.url !== '' ? point.url : 'A point'
}

function durationText(seconds: number): string {
  return seconds < 60 ? `${Math.max(1, Math.round(seconds))} sec` : `${Math.round(seconds / 60)} min`
}

/** A whole recording from session.get as the Recording section draws it. */
export function toRecordingView(recording: BridgeSession): RecordingView {
  const started = new Date(recording.started)
  const startedText = Number.isNaN(started.getTime()) ? '' : `, started ${started.toLocaleTimeString([], { hour: '2-digit', minute: '2-digit' })}`
  return {
    state: 'ready',
    said: recording.said.map((word) => word.text.trim()).filter((text) => text !== ''),
    frames: recording.frames,
    points: recording.points.map(pointText),
    summary: `${durationText(recording.duration)}${startedText}`,
  }
}
