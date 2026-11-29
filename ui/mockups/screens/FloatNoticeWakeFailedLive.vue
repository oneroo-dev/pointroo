<script setup lang="ts">
import FloatNotice from '../../src/parts/FloatNotice.vue'
import type { WakeFailedNotice } from '../../src/types'
import Stage from '../parts/Stage.vue'
import { wakeFailedNotices } from '../data/notices'

const labels = ['No Claude session open', 'Claude Code too old']

const samples = wakeFailedNotices.map((sample, index): { label: string; notice: WakeFailedNotice } => ({
  label: labels[index] ?? '',
  notice: {
    kind: 'wakeFailed',
    id: `sample-${index}`,
    itemId: `item-${index}`,
    project: sample.project,
    reason: sample.reason,
    at: '2026-11-30T09:00:00Z',
  },
}))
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
