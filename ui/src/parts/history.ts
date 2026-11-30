// The project History list: what was asked, the agent's note, the commit and branch, and when it was done. Plain functions, no Vue,
// so the sorting and the search can be tested on their own.
import type { BridgeItem } from '../types'
import { ageText } from '../viewModel'

export interface HistoryRow {
  id: string
  /** The first line of what the user said. */
  asked: string
  /** The agent's done note. Empty when there is none. */
  note: string
  /** The short commit hash, or an empty text. */
  commit: string
  branch: string
  /** When it was done, in milliseconds. Undefined when the app has no date. */
  doneAt: number | undefined
  /** "2 hours ago". */
  age: string
  /** The exact time, for the tooltip. */
  atText: string
}

const shortCommitLength = 7

export function shortCommit(commit: string): string {
  return commit.trim().slice(0, shortCommitLength)
}

function firstLine(text: string): string {
  return (text.split('\n').find((line) => line.trim() !== '') ?? '').trim()
}

export function toHistoryRow(item: BridgeItem, now: Date): HistoryRow {
  const when = item.doneAt ?? item.at
  const time = when === undefined ? Number.NaN : new Date(when).getTime()
  const asked = firstLine(item.said ?? '') || firstLine(item.title)
  return {
    id: item.id,
    asked,
    note: (item.note ?? '').trim(),
    commit: shortCommit(item.commit ?? ''),
    branch: (item.branch ?? '').trim(),
    doneAt: Number.isNaN(time) ? undefined : time,
    age: ageText(when, now),
    atText: Number.isNaN(time) ? '' : new Date(time).toLocaleString(),
  }
}

/** Newest first. A row with no date goes last; rows with the same time keep their order. */
export function sortHistory(rows: HistoryRow[]): HistoryRow[] {
  return [...rows].sort((first, second) => {
    if (first.doneAt === second.doneAt) return 0
    if (first.doneAt === undefined) return 1
    if (second.doneAt === undefined) return -1
    return second.doneAt - first.doneAt
  })
}

/** Every word typed must be found in the asked text, the note, the commit or the branch. Case is ignored. No words keeps every row. */
export function filterHistory(rows: HistoryRow[], query: string): HistoryRow[] {
  const words = query.toLowerCase().split(/\s+/).filter((word) => word !== '')
  if (words.length === 0) return rows
  return rows.filter((row) => {
    const text = `${row.asked}\n${row.note}\n${row.commit}\n${row.branch}`.toLowerCase()
    return words.every((word) => text.includes(word))
  })
}

/** The rows the view draws: sorted newest first, then narrowed by the search. */
export function historyRows(items: BridgeItem[], query: string, now: Date): HistoryRow[] {
  return filterHistory(sortHistory(items.map((item) => toHistoryRow(item, now))), query)
}
