<script setup lang="ts">
import { reactive } from 'vue'
import SettingsScreen from '../../src/parts/SettingsScreen.vue'
import { filterLogLines, scopeFromEvent } from '../../src/autoRunLogScope'
import type { AutoRunLogScope } from '../../src/autoRunLogScope'
import type { SettingsValues } from '../../src/types'
import Stage from '../parts/Stage.vue'

// The real Settings screen with the log open, the way the Open log button of an ended run card opens it (R46).
// The lines are the same ones the fake bridge answers; the filter is the one the fake bridge uses.
const allLines = [
  '2026-11-24T09:00:00Z start /Users/sample/Workspace/tinkeroo: model sonnet, effort medium, budget $5, permission acceptEdits',
  '2026-11-24T09:04:12Z end /Users/sample/Workspace/tinkeroo: exit 0, cost $0.4200',
  '2026-11-24T09:30:00Z start /Users/sample/Workspace/shoproo: model sonnet, effort medium, budget $5, permission acceptEdits',
]

const runScope = scopeFromEvent({ folder: '/Users/sample/Workspace/tinkeroo', since: '2026-11-24T09:00:00Z', until: '2026-11-24T09:04:12Z' })

const values: SettingsValues = {
  sounds: true,
  doubleControl: true,
  escCancels: true,
  redactSecrets: true,
  connectAgents: true,
  showNoSpeech: false,
  holdToTalk: false,
  listenAfterDone: false,
  autoSendSingle: true,
  kitWindow: true,
  locale: 'en-US',
  autoStartAgent: 'claude',
  autoStartModel: 'sonnet',
  autoStartEffort: 'medium',
  autoStartBudget: 2,
  autoStartPermission: 'acceptEdits',
}

interface Sample {
  label: string
  scope: AutoRunLogScope | undefined
  lines: string[]
}

function linesFor(scope: AutoRunLogScope | undefined): string[] {
  return scope === undefined ? allLines : filterLogLines(allLines, scope)
}

const samples = reactive<Sample[]>([
  { label: 'Opened from the run card: only that run', scope: runScope, lines: linesFor(runScope) },
  { label: 'After Show all: the whole log', scope: undefined, lines: allLines },
])

function showAll(sample: Sample): void {
  sample.scope = undefined
  sample.lines = linesFor(undefined)
}
</script>

<template>
  <Stage>
    <div class="samples">
      <section v-for="sample in samples" :key="sample.label" class="sample">
        <p class="sample-label">{{ sample.label }}</p>
        <div class="window">
          <SettingsScreen
            :values="values"
            :permissions="{ microphone: true, screenRecording: false, accessibility: true }"
            :auto-runs="[]"
            :log-lines="sample.lines"
            :log-scope="sample.scope"
            :now="Date.parse('2026-11-24T10:44:00Z')"
            @show-all-log="showAll(sample)"
          />
        </div>
      </section>
    </div>
  </Stage>
</template>

<style scoped>
.samples {
  display: flex;
  flex-direction: column;
  gap: var(--roo-space-section);
}

.sample {
  display: flex;
  flex-direction: column;
  gap: var(--roo-space-item);
}

.sample-label {
  margin: 0;
  font-size: var(--roo-p-size-13);
  color: var(--roo-muted);
}

.window {
  width: 960px;
  border: 1px solid var(--roo-border);
  border-radius: var(--roo-p-radius-card);
  overflow: hidden;
}
</style>
