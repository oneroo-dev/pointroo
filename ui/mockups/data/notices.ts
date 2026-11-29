/** A done notice, from done.recent: the project, the agent's note and the screens before and after. */
export interface DoneNoticeSample {
  project: string
  agent: string
  note: string
}

export const doneNotice: DoneNoticeSample = {
  project: 'Tinkeroo',
  agent: 'Claude Code',
  note: 'Moved Delete to the left of the row and made it red.',
}

/** An auto run that ended: the project, the exit code (not 0 = error) and the cost when the run gave one. */
export interface AutoRunNoticeSample {
  project: string
  exitCode: number
  cost?: number
}

export const autoRunNotices: AutoRunNoticeSample[] = [
  { project: 'Tinkeroo', exitCode: 0, cost: 0.42 },
  { project: 'Tinkeroo', exitCode: 1, cost: 0.08 },
  { project: 'Shellroo', exitCode: 0 },
]

/** A recording that could not wake its project's Claude session: the project and why. */
export interface WakeFailedNoticeSample {
  project: string
  reason: 'no-session' | 'too-old'
}

export const wakeFailedNotices: WakeFailedNoticeSample[] = [
  { project: 'Tinkeroo', reason: 'no-session' },
  { project: 'Shellroo', reason: 'too-old' },
]

/** A question notice, from questions.list: the text may run to two lines, up to three choices. */
export interface QuestionNoticeSample {
  project: string
  agent: string
  text: string
  choices: string[]
}

export const questionNotice: QuestionNoticeSample = {
  project: 'Tinkeroo',
  agent: 'Claude Code',
  text: 'Should Delete ask before it removes a row, or only when more than one row is picked?',
  choices: ['Yes, ask first', 'No', 'Only when many are picked'],
}
