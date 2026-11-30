// R46: the auto-start log for one run: the filter, the call params, the titles, the fake bridge, and the store's one-run / Show all state.
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'

// The store and the bridge file read `window` when they load, and this runs in plain node.
vi.hoisted(() => {
  ;(globalThis as { window?: unknown }).window = globalThis
})

import { filterLogLines, lineNamesFolder, logDescription, logRequest, logTitle, scopeFromEvent } from './autoRunLogScope'
import { createFakeBridge } from './fakeBridge'
import { createStore } from './store'

const tinkeroo = '/Users/sample/Workspace/tinkeroo'
const lines = [
  `2026-11-24T09:00:00Z start ${tinkeroo}: model sonnet`,
  `2026-11-24T09:04:12Z end ${tinkeroo}: exit 0, cost $0.4200`,
  '2026-11-24T09:30:00Z start /Users/sample/Workspace/shoproo: model sonnet',
  `2026-11-24T10:00:00Z skipped ${tinkeroo}: no open items`,
  `2026-11-24T10:05:00Z stopped by user ${tinkeroo}`,
  '2026-11-24T10:06:00Z start /Users/sample/Workspace/tinkeroo-web: model sonnet',
]

beforeEach(() => {
  vi.useFakeTimers()
})

afterEach(() => {
  vi.useRealTimers()
})

describe('the one-run filter', () => {
  it('it_keeps_only_the_lines_that_name_the_folder', () => {
    expect(filterLogLines(lines, { folder: tinkeroo })).toEqual([lines[0], lines[1], lines[3], lines[4]])
  })

  it('it_does_not_match_a_folder_that_only_starts_the_same', () => {
    expect(lineNamesFolder(lines[5] ?? '', tinkeroo)).toBe(false)
    expect(lineNamesFolder(lines[5] ?? '', `${tinkeroo}-web`)).toBe(true)
  })

  it('it_ignores_a_slash_at_the_end_of_the_folder', () => {
    expect(filterLogLines(lines, { folder: `${tinkeroo}/` })).toEqual(filterLogLines(lines, { folder: tinkeroo }))
  })

  it('it_keeps_only_the_lines_inside_since_and_until_with_both_ends_included', () => {
    const scope = { folder: tinkeroo, since: '2026-11-24T09:00:00Z', until: '2026-11-24T09:04:12Z' }
    expect(filterLogLines(lines, scope)).toEqual([lines[0], lines[1]])
  })

  it('it_keeps_a_line_2_seconds_after_until_and_drops_one_3_seconds_after', () => {
    const graceLines = [
      `2026-11-24T09:04:12Z end ${tinkeroo}: exit 0`,
      `2026-11-24T09:04:14Z skipped ${tinkeroo}: 2 seconds after until`,
      `2026-11-24T09:04:15Z skipped ${tinkeroo}: 3 seconds after until`,
    ]
    const scope = { folder: tinkeroo, since: '2026-11-24T09:00:00Z', until: '2026-11-24T09:04:12Z' }
    expect(filterLogLines(graceLines, scope)).toEqual([graceLines[0], graceLines[1]])
  })

  it('it_filters_by_folder_only_when_since_is_missing', () => {
    expect(filterLogLines(lines, { folder: tinkeroo, until: '2026-11-24T09:04:12Z' })).toEqual([lines[0], lines[1]])
  })

  it('it_returns_no_lines_when_the_folder_is_not_in_the_log', () => {
    expect(filterLogLines(lines, { folder: '/Users/sample/Workspace/other' })).toEqual([])
  })
})

describe('the call params and the words', () => {
  it('it_asks_for_the_whole_log_without_a_scope', () => {
    expect(logRequest(50, undefined)).toEqual({ lines: 50 })
  })

  it('it_adds_folder_since_and_until_for_one_run', () => {
    expect(logRequest(50, { folder: tinkeroo, since: 'a', until: 'b' })).toEqual({ lines: 50, folder: tinkeroo, since: 'a', until: 'b' })
    expect(logRequest(50, { folder: tinkeroo })).toEqual({ lines: 50, folder: tinkeroo })
  })

  it('it_reads_a_scope_from_the_event_and_none_from_an_empty_event', () => {
    expect(scopeFromEvent({})).toBeUndefined()
    expect(scopeFromEvent(undefined)).toBeUndefined()
    expect(scopeFromEvent({ folder: '' })).toBeUndefined()
    expect(scopeFromEvent({ folder: tinkeroo, until: 'b' })).toEqual({ folder: tinkeroo, until: 'b' })
  })

  it('it_names_the_project_in_the_title_for_one_run', () => {
    expect(logTitle(undefined)).toBe('Log')
    expect(logTitle({ folder: tinkeroo })).toBe('Log for tinkeroo')
    expect(logDescription(undefined)).not.toBe(logDescription({ folder: tinkeroo }))
  })
})

describe('the fake bridge', () => {
  it('it_answers_only_the_lines_of_the_folder_and_time_that_were_asked_for', async () => {
    const fake = createFakeBridge()
    const whole = fake.call('autoRuns.log', { lines: 50 })
    const oneFolder = fake.call('autoRuns.log', { lines: 50, folder: tinkeroo })
    const oneRun = fake.call('autoRuns.log', { lines: 50, folder: tinkeroo, since: '2026-11-24T09:00:00Z', until: '2026-11-24T09:00:00Z' })
    await vi.advanceTimersByTimeAsync(500)
    expect((await whole).lines.length).toBe(3)
    expect((await oneFolder).lines.length).toBe(2)
    expect((await oneRun).lines.length).toBe(1)
    expect((await oneRun).lines[0]).toContain('start /Users/sample/Workspace/tinkeroo:')
  })

  it('it_counts_the_newest_lines_after_the_filter', async () => {
    const fake = createFakeBridge()
    const reply = fake.call('autoRuns.log', { lines: 1, folder: tinkeroo })
    await vi.advanceTimersByTimeAsync(500)
    expect((await reply).lines).toEqual([expect.stringContaining('end /Users/sample/Workspace/tinkeroo:')])
  })
})

describe('the store: one run, then Show all', () => {
  it('it_shows_only_that_run_when_autolog_show_has_a_folder', async () => {
    const fake = createFakeBridge()
    const callSpy = vi.spyOn(fake, 'call')
    const store = createStore(fake)
    const stop = store.start()
    await vi.advanceTimersByTimeAsync(500)
    ;(globalThis as unknown as { pointrooDev: { showLog(data?: { folder: string }): void } }).pointrooDev.showLog({ folder: tinkeroo })
    await vi.advanceTimersByTimeAsync(1000)
    expect(store.view).toBe('settings')
    expect(callSpy).toHaveBeenCalledWith('autoRuns.log', { lines: 50, folder: tinkeroo })
    expect(store.autoRunLogScope).toEqual({ folder: tinkeroo })
    expect(store.autoRunLog?.length).toBe(2)
    stop()
  })

  it('it_shows_the_whole_log_again_on_show_all', async () => {
    const store = createStore(createFakeBridge())
    const opening = store.showAutoRunLog({ folder: tinkeroo })
    await vi.advanceTimersByTimeAsync(1000)
    await opening
    expect(store.autoRunLog?.length).toBe(2)
    const all = store.showWholeAutoRunLog()
    await vi.advanceTimersByTimeAsync(500)
    await all
    expect(store.autoRunLogScope).toBeUndefined()
    expect(store.autoRunLog?.length).toBe(3)
  })

  it('it_keeps_the_one_run_choice_on_refresh', async () => {
    const store = createStore(createFakeBridge())
    const opening = store.showAutoRunLog({ folder: tinkeroo })
    await vi.advanceTimersByTimeAsync(1000)
    await opening
    const refreshing = store.loadAutoRunLog()
    await vi.advanceTimersByTimeAsync(500)
    await refreshing
    expect(store.autoRunLog?.length).toBe(2)
  })

  it('it_opens_the_whole_log_when_the_event_has_no_folder_and_forgets_the_run_on_hide', async () => {
    const store = createStore(createFakeBridge())
    const opening = store.showAutoRunLog({})
    await vi.advanceTimersByTimeAsync(1000)
    await opening
    expect(store.autoRunLogScope).toBeUndefined()
    expect(store.autoRunLog?.length).toBe(3)
    const again = store.showAutoRunLog({ folder: tinkeroo })
    await vi.advanceTimersByTimeAsync(1000)
    await again
    store.hideAutoRunLog()
    expect(store.autoRunLog).toBeUndefined()
    expect(store.autoRunLogScope).toBeUndefined()
  })
})
