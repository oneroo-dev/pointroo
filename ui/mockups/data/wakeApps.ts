import type { Item, WakeSettingsView } from '../../src/parts/types'
import { sessionLabel } from '../../src/viewModel'
import { asks, pointrooWaiting, waiting, working } from './items'

/** A long session name, the kind Claude gives a session by itself. It is here so the cut-off can be checked. */
export const longSessionName = 'Plan per-team Slack alert settings in Transit'

/** The real label builder: only the session name is shortened (18 characters at most, three dots included), the app is always whole. */
export { sessionLabel }

/** Two Claude apps are open: each wake holds the session name and the app it runs in. */
export const wakeItemsTwoApps: Item[] = [
  { ...working, id: 'wa1', wake: { kind: 'woke', name: 'Tinkeroo', app: 'Claude' } },
  { ...pointrooWaiting, id: 'wa2', wake: { kind: 'woke', name: 'Pointroo', app: 'Claude Account 2' } },
  { ...waiting, id: 'wa3', wake: { kind: 'woke', name: longSessionName, app: 'Claude Account 2' } },
  { ...asks, id: 'wa4', wake: { kind: 'woke', name: 'Pointroo', app: 'Claude' } },
]

/** One Claude app is open: the wake line is the same as today, the session name alone. */
export const wakeItemsOneApp: Item[] = [
  { ...working, id: 'wo1', wake: { kind: 'woke', name: 'Tinkeroo' } },
  { ...pointrooWaiting, id: 'wo2', wake: { kind: 'woke', name: 'Pointroo' } },
  { ...waiting, id: 'wo3', wake: { kind: 'woke', name: longSessionName } },
]

/** Settings with two Claude apps open: two sessions are both called "Pointroo", told apart by the app. */
export const wakeSettingsTwoApps: WakeSettingsView = {
  enabled: true,
  owners: [
    { projectId: 'tinkeroo', name: 'Tinkeroo', owner: 'auto' },
    { projectId: 'pointroo', name: 'Pointroo', owner: 'pointroo-account-2' },
    { projectId: 'transit', name: 'Transit', owner: 'transit-plan' },
    { projectId: 'tableroo', name: 'Tableroo', owner: 'auto' },
  ],
  sessions: [
    { value: 'tinkeroo-main', label: sessionLabel('Tinkeroo', 'Claude') },
    { value: 'pointroo-main', label: sessionLabel('Pointroo', 'Claude') },
    { value: 'pointroo-account-2', label: sessionLabel('Pointroo', 'Claude Account 2') },
    { value: 'transit-plan', label: sessionLabel(longSessionName, 'Claude Account 2') },
    { value: 'tableroo-main', label: sessionLabel('Tableroo', 'Claude') },
  ],
  lastWake: `Last: woke ${sessionLabel('Pointroo', 'Claude Account 2')} for pointroo, 2 min ago`,
}

/** The same settings after a wake of the long-named session: the Last line uses the same shortened label. */
export const wakeSettingsTwoAppsLongLast: WakeSettingsView = {
  ...wakeSettingsTwoApps,
  lastWake: `Last: woke ${sessionLabel(longSessionName, 'Claude Account 2')} for transit, 2 min ago`,
}

/** Settings with one Claude app open: the labels are the session names alone, as today. */
export const wakeSettingsOneApp: WakeSettingsView = {
  enabled: true,
  owners: [
    { projectId: 'tinkeroo', name: 'Tinkeroo', owner: 'auto' },
    { projectId: 'pointroo', name: 'Pointroo', owner: 'pointroo-main' },
    { projectId: 'transit', name: 'Transit', owner: 'transit-plan' },
    { projectId: 'tableroo', name: 'Tableroo', owner: 'auto' },
  ],
  sessions: [
    { value: 'tinkeroo-main', label: 'Tinkeroo' },
    { value: 'pointroo-main', label: 'Pointroo' },
    { value: 'transit-plan', label: longSessionName },
    { value: 'tableroo-main', label: 'Tableroo' },
  ],
  lastWake: 'Last: woke Pointroo for pointroo, 2 min ago',
}

/** The picker's choices as the real Wake group builds them: "Automatic" first, then every open session. */
export function pickerOptions(settings: WakeSettingsView): { value: string; label: string }[] {
  return [{ value: 'auto', label: 'Automatic' }, ...settings.sessions.map((session) => ({ value: session.value, label: session.label }))]
}
