<script setup lang="ts">
import FloatNotice from '../../src/parts/FloatNotice.vue'
import type { AutoRunNotice } from '../../src/types'
import Stage from '../parts/Stage.vue'
import { autoRunNotices } from '../data/notices'

const labels = ['Ended, with cost', 'Ended with an error', 'Ended, no cost']

const samples = autoRunNotices.map((sample, index): { label: string; notice: AutoRunNotice } => {
  const notice: AutoRunNotice = {
    kind: 'autoRun',
    id: `sample-${index}`,
    project: sample.project,
    folder: `/Users/me/Workspace/${sample.project.toLowerCase()}`,
    endedAt: '2026-11-30T09:00:00Z',
    exitCode: sample.exitCode,
  }
  if (sample.cost !== undefined) notice.cost = sample.cost
  return { label: labels[index] ?? '', notice }
})
</script>

<template>
  <Stage>
    <div class="samples">
      <section v-for="sample in samples" :key="sample.notice.id" class="sample">
        <p class="sample-label">{{ sample.label }}</p>
        <FloatNotice :notice="sample.notice" />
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
</style>
