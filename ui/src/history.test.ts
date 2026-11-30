// F5: the project History list: newest first, the first line of what was asked, the short commit, and the search.
import { describe, expect, it } from 'vitest'

import { filterHistory, historyRows, shortCommit, sortHistory, toHistoryRow } from './parts/history'
import type { BridgeItem } from './types'

const now = new Date('2026-11-30T12:00:00Z')

function done(id: string, doneAt: string | undefined, extra: Partial<BridgeItem> = {}): BridgeItem {
  const item: BridgeItem = { id, session: 's', n: 1, title: `Title ${id}`, body: '', crops: [], cropURLs: [], status: 'done', alsoSaid: [], said: `Said ${id}`, ...extra }
  if (doneAt !== undefined) item.doneAt = doneAt
  return item
}

describe('the history rows', () => {
  it('it_sorts_newest_first_and_puts_rows_with_no_date_last', () => {
    const items = [done('old', '2026-11-28T10:00:00Z'), done('none', undefined), done('new', '2026-11-30T11:00:00Z'), done('mid', '2026-11-29T10:00:00Z')]
    const rows = sortHistory(items.map((item) => toHistoryRow(item, now)))
    expect(rows.map((row) => row.id)).toEqual(['new', 'mid', 'old', 'none'])
  })

  it('it_keeps_the_order_of_rows_with_the_same_time', () => {
    const items = [done('a', '2026-11-30T11:00:00Z'), done('b', '2026-11-30T11:00:00Z')]
    expect(sortHistory(items.map((item) => toHistoryRow(item, now))).map((row) => row.id)).toEqual(['a', 'b'])
  })

  it('it_uses_the_first_line_of_what_was_said_and_falls_back_to_the_title', () => {
    expect(toHistoryRow(done('a', undefined, { said: 'Move it away.\nAnd make it red.' }), now).asked).toBe('Move it away.')
    expect(toHistoryRow(done('b', undefined, { said: '' }), now).asked).toBe('Title b')
  })

  it('it_shortens_the_commit_and_leaves_out_what_is_missing', () => {
    expect(shortCommit('4f2a9c1e07b3d5')).toBe('4f2a9c1')
    const bare = toHistoryRow(done('a', '2026-11-30T11:00:00Z'), now)
    expect(bare.commit).toBe('')
    expect(bare.branch).toBe('')
    expect(bare.note).toBe('')
    expect(bare.age).toBe('1 hour ago')
  })

  it('it_falls_back_to_the_recording_date_when_there_is_no_done_date', () => {
    expect(toHistoryRow(done('a', undefined, { at: '2026-11-30T11:30:00Z' }), now).age).toBe('30 min ago')
  })
})

describe('the history search', () => {
  const rows = [
    toHistoryRow(done('a', '2026-11-30T11:00:00Z', { said: 'Move the delete button', note: 'Made it red', commit: '4f2a9c1e07', branch: 'tinkeroo/delete' }), now),
    toHistoryRow(done('b', '2026-11-29T11:00:00Z', { said: 'Round the cards', note: 'Used the medium radius' }), now),
  ]

  it('it_keeps_every_row_when_the_box_is_empty', () => {
    expect(filterHistory(rows, '')).toHaveLength(2)
    expect(filterHistory(rows, '   ')).toHaveLength(2)
  })

  it('it_finds_words_in_the_asked_text_the_note_the_commit_and_the_branch_ignoring_case', () => {
    expect(filterHistory(rows, 'DELETE').map((row) => row.id)).toEqual(['a'])
    expect(filterHistory(rows, 'radius').map((row) => row.id)).toEqual(['b'])
    expect(filterHistory(rows, '4f2a9c1').map((row) => row.id)).toEqual(['a'])
    expect(filterHistory(rows, 'tinkeroo/').map((row) => row.id)).toEqual(['a'])
  })

  it('it_needs_every_word_and_can_match_nothing', () => {
    expect(filterHistory(rows, 'delete red').map((row) => row.id)).toEqual(['a'])
    expect(filterHistory(rows, 'delete radius')).toEqual([])
  })

  it('it_sorts_and_then_narrows_in_one_step', () => {
    const items = [done('old', '2026-11-28T10:00:00Z', { said: 'Fix the label' }), done('new', '2026-11-30T11:00:00Z', { said: 'Fix the title' })]
    expect(historyRows(items, 'fix', now).map((row) => row.id)).toEqual(['new', 'old'])
    expect(historyRows(items, 'label', now).map((row) => row.id)).toEqual(['old'])
  })
})
