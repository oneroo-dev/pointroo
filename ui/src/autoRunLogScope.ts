// R46: the auto-start log for one run. The page and the fake bridge share these small pure helpers, so the one-run filter and
// the "Show all" state can be tested without a component. The real filter lives in Swift (phase 2) and must give the same lines.
import { projectShortName } from './parts/autoStart'

/** One run's slice of the log: its project folder, and when it started and ended (ISO text). Time parts are left out when unknown. */
export interface AutoRunLogScope {
  folder: string
  since?: string
  until?: string
}

/** What the autoRuns.log call takes. */
export interface AutoRunLogRequest {
  lines?: number
  folder?: string
  since?: string
  until?: string
}

/** What the autolog.show event carries. Nothing at all means the whole log (the Settings Log button). */
export interface AutoRunLogShowData {
  folder?: string
  since?: string
  until?: string
}

/** The call params for the newest `count` lines, narrowed to one run when a scope is given. */
export function logRequest(count: number, scope: AutoRunLogScope | undefined): AutoRunLogRequest {
  if (scope === undefined) return { lines: count }
  return { lines: count, folder: scope.folder, ...(scope.since === undefined ? {} : { since: scope.since }), ...(scope.until === undefined ? {} : { until: scope.until }) }
}

/** The scope an autolog.show event asks for. Undefined when the event has no folder: the whole log. */
export function scopeFromEvent(data: AutoRunLogShowData | undefined): AutoRunLogScope | undefined {
  if (data === undefined || data.folder === undefined || data.folder === '') return undefined
  return { folder: data.folder, ...(data.since === undefined ? {} : { since: data.since }), ...(data.until === undefined ? {} : { until: data.until }) }
}

/** The name above the log: "Log" for the whole log, "Log for tinkeroo" for one run. */
export function logTitle(scope: AutoRunLogScope | undefined): string {
  return scope === undefined ? 'Log' : `Log for ${projectShortName(scope.folder)}`
}

/** The line under the name. */
export function logDescription(scope: AutoRunLogScope | undefined): string {
  return scope === undefined ? 'What Auto-start did, newest last.' : 'Only this run. Newest last.'
}

function withoutTrailingSlash(path: string): string {
  return path.length > 1 && path.endsWith('/') ? path.slice(0, -1) : path
}

/** The time at the start of a log line ("2026-11-24T09:00:00Z start ..."), in milliseconds. NaN when the line has none. */
export function lineTime(line: string): number {
  return Date.parse(line.split(' ', 1)[0] ?? '')
}

/** True when the folder is named in the line, as a whole word: "start /a/b: ..." matches /a/b but not /a/bc. */
export function lineNamesFolder(line: string, folder: string): boolean {
  const wanted = withoutTrailingSlash(folder)
  if (wanted === '') return false
  let from = 0
  for (;;) {
    const found = line.indexOf(wanted, from)
    if (found === -1) return false
    const before = line[found - 1]
    const after = line[found + wanted.length]
    if (before === ' ' && (after === undefined || after === ':' || after === ' ')) return true
    from = found + 1
  }
}

/** How long after a run's end time its last log line may still count as the run's. Matches AutoStart.logEndGraceSeconds in Swift. */
export const logEndGraceMilliseconds = 2000

/** The lines that belong to one run: the folder is named, and the time is inside since..until plus the grace (both ends included) when given. */
export function filterLogLines(lines: string[], scope: AutoRunLogScope): string[] {
  const since = scope.since === undefined ? Number.NaN : Date.parse(scope.since)
  const until = scope.until === undefined ? Number.NaN : Date.parse(scope.until)
  return lines.filter((line) => {
    if (!lineNamesFolder(line, scope.folder)) return false
    const time = lineTime(line)
    if (Number.isFinite(since) && !(time >= since)) return false
    if (Number.isFinite(until) && !(time <= until + logEndGraceMilliseconds)) return false
    return true
  })
}
