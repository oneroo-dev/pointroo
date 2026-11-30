// The Setup rows on macOS 14 and 15 (older speech engine) and on macOS 26: the words the page picks from the row detail.
import { describe, expect, it } from 'vitest'
import { speechUnavailableWords, toSetupRows } from './viewModel'
import type { BridgeSetupRow } from './types'

function rowFor(bridgeRow: BridgeSetupRow) {
  return toSetupRows([bridgeRow])[0]
}

describe('speech model row', () => {
  it('says Checking... while busy on the older engine', () => {
    expect(rowFor({ id: 'speech', state: 'busy', detail: 'older' })).toEqual({ id: 'speech', label: 'Speech model', state: 'busy', busyLabel: 'Checking...' })
  })

  it('says Downloading... while busy on macOS 26', () => {
    expect(rowFor({ id: 'speech', state: 'busy' })).toEqual({ id: 'speech', label: 'Speech model', state: 'busy', busyLabel: 'Downloading...' })
  })

  it('tells how to turn on Dictation when the older engine has no speech for the language', () => {
    const row = rowFor({ id: 'speech', state: 'todo', detail: 'unavailable', action: 'retrySpeech' })
    expect(row?.description).toBe('No on-device speech for your language. Turn on Dictation in System Settings, Keyboard, then Retry.')
    expect(row?.description).toBe(speechUnavailableWords)
    expect(row?.actionLabel).toBe('Retry')
    expect(row?.state).toBe('todo')
  })

  it('keeps the download words when the download failed on macOS 26', () => {
    expect(rowFor({ id: 'speech', state: 'todo', detail: 'failed', action: 'retrySpeech' })).toEqual({
      id: 'speech',
      label: 'Speech model',
      description: 'The download did not finish.',
      state: 'todo',
      actionLabel: 'Retry',
    })
  })

  it('shows Ready when done', () => {
    expect(rowFor({ id: 'speech', state: 'done' })).toEqual({ id: 'speech', label: 'Speech model', state: 'done', doneLabel: 'Ready' })
  })
})

describe('speech recognition row', () => {
  const description = 'Lets Pointroo turn what you say into text on this Mac.'

  it('has an Allow button when not asked yet', () => {
    expect(rowFor({ id: 'speechRecognition', state: 'todo', action: 'allowSpeechRecognition' })).toEqual({
      id: 'speechRecognition',
      label: 'Speech recognition',
      description,
      state: 'todo',
      actionLabel: 'Allow',
    })
  })

  it('says Allowed when done', () => {
    expect(rowFor({ id: 'speechRecognition', state: 'done' })).toEqual({
      id: 'speechRecognition',
      label: 'Speech recognition',
      description,
      state: 'done',
      doneLabel: 'Allowed',
    })
  })

  it('sends the user to System Settings after a no', () => {
    expect(rowFor({ id: 'speechRecognition', state: 'todo', detail: 'denied', action: 'openSpeechRecognitionSettings' })).toEqual({
      id: 'speechRecognition',
      label: 'Speech recognition',
      description: 'You said no before. Turn it on in System Settings.',
      state: 'todo',
      actionLabel: 'Open System Settings',
    })
  })

  it('keeps the other permission rows as they were', () => {
    expect(rowFor({ id: 'microphone', state: 'todo', action: 'allowMicrophone' })).toEqual({ id: 'microphone', label: 'Microphone', state: 'todo', actionLabel: 'Allow' })
  })
})
