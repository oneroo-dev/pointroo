// The app name in the wake line, the session picker and the Last line: shown only when two or more Claude apps are open.
import { describe, expect, it } from 'vitest'

import type { BridgeItem, BridgeWakeSettings } from './types'
import { sessionLabel, toViewItem, toWakeNote, toWakeSettings } from './viewModel'

const longName = 'Plan per-team Slack alert settings in Transit'

function bridgeItem(wake?: BridgeItem['wake']): BridgeItem {
  const item: BridgeItem = { id: 'a#1', session: 'a', n: 1, title: 'Fix it', body: 'body', crops: [], cropURLs: [], status: 'open', alsoSaid: [], project: '/w/tinkeroo' }
  if (wake !== undefined) item.wake = wake
  return item
}

describe('sessionLabel', () => {
  it('it_joins_a_short_name_and_the_app_with_a_middle_dot', () => {
    expect(sessionLabel('Pointroo', 'Claude Account 2')).toBe('Pointroo · Claude Account 2')
  })

  it('it_keeps_a_name_of_exactly_18_characters', () => {
    const name = 'abcdefghijklmnopqr'
    expect(name).toHaveLength(18)
    expect(sessionLabel(name, 'Claude')).toBe(`${name} · Claude`)
  })

  it('it_shortens_a_long_name_to_18_characters_with_the_dots_and_keeps_the_app_whole', () => {
    const label = sessionLabel(longName, 'Claude Account 2')
    expect(label).toBe('Plan per-team Sla… · Claude Account 2')
    expect(label.split(' · ')[0]).toHaveLength(18)
  })

  it('it_returns_the_name_unchanged_without_an_app', () => {
    expect(sessionLabel(longName)).toBe(longName)
    expect(sessionLabel(longName, undefined)).toBe(longName)
  })
})

describe('the wake note with the app', () => {
  it('it_adds_the_app_to_a_woke_note_only_when_showApps_is_on', () => {
    const wake = { result: 'sent', name: 'Pointroo', app: 'Claude Account 2' }
    expect(toWakeNote(wake, true)).toEqual({ kind: 'woke', name: 'Pointroo', app: 'Claude Account 2' })
    expect(toWakeNote(wake, false)).toEqual({ kind: 'woke', name: 'Pointroo' })
    expect(toWakeNote(wake)).toEqual({ kind: 'woke', name: 'Pointroo' })
  })

  it('it_leaves_the_app_out_when_the_wake_has_none_or_has_no_session_name', () => {
    expect(toWakeNote({ result: 'sent', name: 'Pointroo' }, true)).toEqual({ kind: 'woke', name: 'Pointroo' })
    expect(toWakeNote({ result: 'sent', app: 'Claude' }, true)).toEqual({ kind: 'woke' })
  })

  it('it_puts_the_app_on_the_item_wake_with_showApps_and_not_without', () => {
    const item = bridgeItem({ result: 'sent', name: 'Pointroo', app: 'Claude' })
    const now = new Date()
    expect(toViewItem(item, undefined, now, [], true).wake).toEqual({ kind: 'woke', name: 'Pointroo', app: 'Claude' })
    expect(toViewItem(item, undefined, now, [], false).wake).toEqual({ kind: 'woke', name: 'Pointroo' })
    expect(toViewItem(item, undefined, now).wake).toEqual({ kind: 'woke', name: 'Pointroo' })
  })
})

describe('the Wake group with the app', () => {
  const at = new Date(Date.now() - 120000).toISOString()
  const base: BridgeWakeSettings = {
    enabled: true,
    owners: [],
    sessions: [
      { id: 's1', name: 'Pointroo', app: 'Claude' },
      { id: 's2', name: 'Pointroo', app: 'Claude Account 2' },
      { id: 's3', name: longName, app: 'Claude Account 2' },
      { id: 's4', name: 'Old one' },
    ],
    last: { project: 'pointroo', name: 'Pointroo', app: 'Claude Account 2', at },
  }

  it('it_labels_the_sessions_and_the_last_line_with_the_app_when_showApps_is_on', () => {
    const view = toWakeSettings({ ...base, showApps: true }, new Date())
    expect(view.sessions.map((session) => session.label)).toEqual([
      'Pointroo · Claude',
      'Pointroo · Claude Account 2',
      'Plan per-team Sla… · Claude Account 2',
      'Old one',
    ])
    expect(view.lastWake).toBe('Last: woke Pointroo · Claude Account 2 for pointroo, 2 min ago')
  })

  it('it_shortens_a_long_name_in_the_last_line_too', () => {
    const view = toWakeSettings({ ...base, showApps: true, last: { project: 'transit', name: longName, app: 'Claude Account 2', at } }, new Date())
    expect(view.lastWake).toBe('Last: woke Plan per-team Sla… · Claude Account 2 for transit, 2 min ago')
  })

  it('it_shows_plain_names_when_showApps_is_off_or_missing', () => {
    for (const flag of [false, undefined]) {
      const settings: BridgeWakeSettings = flag === undefined ? base : { ...base, showApps: flag }
      const view = toWakeSettings(settings, new Date())
      expect(view.sessions.map((session) => session.label)).toEqual(['Pointroo', 'Pointroo', longName, 'Old one'])
      expect(view.lastWake).toBe('Last: woke Pointroo for pointroo, 2 min ago')
    }
  })
})
