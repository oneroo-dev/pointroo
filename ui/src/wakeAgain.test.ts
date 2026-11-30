// R48: "Wake again" asks the app to run the wake once more. The fake bridge answers sent and keeps it on the item.
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'

// The bridge file reads `window` when it loads, and this runs in plain node.
vi.hoisted(() => {
  ;(globalThis as { window?: unknown }).window = globalThis
})

import { createFakeBridge } from './fakeBridge'

beforeEach(() => {
  vi.useFakeTimers()
})

afterEach(() => {
  vi.useRealTimers()
})

describe('wake again in the fake bridge', () => {
  it('it_answers_sent_and_puts_sent_on_the_item', async () => {
    const fake = createFakeBridge()
    const listed = fake.call('items.list', {})
    await vi.advanceTimersByTimeAsync(500)
    const result = await listed
    if (!('items' in result)) throw new Error('the fake bridge answered with groups, not items')
    const first = result.items[0]
    if (first === undefined) throw new Error('the fake bridge has no items')

    const reply = fake.call('wake.again', { id: first.id })
    await vi.advanceTimersByTimeAsync(500)
    expect(await reply).toEqual({ result: 'sent' })

    const read = fake.call('items.get', { id: first.id })
    await vi.advanceTimersByTimeAsync(500)
    expect((await read).item.wake).toEqual({ result: 'sent' })
  })
})
