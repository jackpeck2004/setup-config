import { expect, mock, test } from 'claude-code/testing'

import { toLabel } from './register'

type Setup = { env?: Record<string, string>; label?: string; reply?: string; panes?: object[]; nameSource?: string }

const PANES = [
  { pane_id: 'w1:p1', tab_id: 'w1:t1', agent: 'claude' },
  { pane_id: 'w1:p2', tab_id: 'w1:t1', agent: 'claude' },
]

// A fake herdr and session registry; `state` is what a test changes and reads.
function world(on: any, setup: Setup = {}) {
  const state = {
    title: 'Add multi-factor authentication',
    label: setup.label ?? '1',
    reply: setup.reply ?? 'MFA',
    asked: [] as string[],
    renamed: [] as string[],
  }
  const env: Record<string, string> = setup.env ?? { HERDR_ENV: '1', HERDR_PANE_ID: 'w1:p1', HOME: '/h' }
  const store = new Map<string, unknown>()
  const clock = mock.clock(on)
  on('env.get', (_: unknown, e: any) => ({ value: env[e.name] }))
  on('session.id', () => ({ value: 's1' }))
  on('store.get', (_: unknown, e: any) => ({ value: store.get(e.key) }))
  on('store.set', (_: unknown, e: any) => {
    store.set(e.key, e.value)
    return { value: undefined }
  })
  on('fs.list', () => ({ value: [{ name: '1.json', kind: 'file', size: 1, mtimeMs: 0, isLink: false }] }))
  on('fs.read', () => ({
    value: JSON.stringify({ sessionId: 's1', name: state.title, nameSource: setup.nameSource ?? 'auto' }),
  }))
  on('model.complete', (_: unknown, e: any) => {
    state.asked.push(e.prompt)
    return { value: { isAnswered: true, text: state.reply, usage: {} } }
  })
  on('process.run', (_: unknown, e: any) => {
    const [, noun, verb, , label] = e.argv
    if (verb === 'rename') {
      state.label = label
      state.renamed.push(label)
    }
    const result = noun === 'pane' ? { panes: setup.panes ?? PANES } : { tab: { label: state.label } }
    return { value: { exitCode: 0, stdout: JSON.stringify({ result }), stderr: '' } }
  })
  on('session.start', (_: unknown, e: any) => ({ cwd: e.cwd }))

  return { state, clock }
}

const START = { cwd: '/w', surface: 'terminal', isInteractive: true } as const

test('labels are at most two clean words', () => {
  expect(toLabel('"MFA".\n')).toBe('MFA')
  expect(toLabel('Next.js')).toBe('Next.js')
  expect(toLabel('Refactor invoice PDF export')).toBe('')
  expect(toLabel('Refactor invoice PDF export → **PDF Export**')).toBe('PDF Export')
  expect(toLabel('--help')).toBe('help')
  expect(toLabel(' \n')).toBe('')
})

test('names a numbered tab, once per title', async ($, on) => {
  const { state, clock } = world(on)
  await $.session.start(START)
  await clock.advance(20_000)
  expect(state.renamed).toEqual(['MFA'])
  expect(state.asked).toHaveLength(1)

  state.title = 'Fix Stripe webhooks'
  state.reply = 'Webhooks'
  await clock.advance(5_000)
  expect(state.renamed).toEqual(['MFA', 'Webhooks'])
})

test('leaves a tab the person renamed', async ($, on) => {
  const { state, clock } = world(on)
  await $.session.start(START)
  await clock.advance(5_000)
  state.label = 'mine'
  state.title = 'Something else'
  await clock.advance(20_000)
  expect(state.renamed).toEqual(['MFA'])
  expect(state.asked).toHaveLength(1)
})

test('does nothing from a second agent pane', async ($, on) => {
  const { state, clock } = world(on, { env: { HERDR_ENV: '1', HERDR_PANE_ID: 'w1:p2', HOME: '/h' } })
  await $.session.start(START)
  await clock.advance(20_000)
  expect(state.asked).toEqual([])
  expect(state.renamed).toEqual([])
})

test('does nothing outside herdr', async ($, on) => {
  const { state, clock } = world(on, { env: { HOME: '/h' } })
  await $.session.start(START)
  await clock.advance(20_000)
  expect(state.asked).toEqual([])
})

test('waits for a real title', async ($, on) => {
  const { state, clock } = world(on, { nameSource: 'derived' })
  await $.session.start(START)
  await clock.advance(20_000)
  expect(state.asked).toEqual([])
})

test('stops asking after three unusable replies', async ($, on) => {
  const { state, clock } = world(on, { reply: '...' })
  await $.session.start(START)
  await clock.advance(60_000)
  expect(state.asked).toHaveLength(3)
  expect(state.renamed).toEqual([])
})
