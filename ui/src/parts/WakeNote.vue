<script setup lang="ts">
// One small line next to "Sent to X": what the wake did for this recording.
import { computed } from 'vue'
import { RooButton } from '@roo/kit/controls'
import type { WakeNote } from './types'

// With `again` on, a "no-session" note also shows a small "Wake again" button (the item view; the list rows leave it off).
const props = withDefaults(defineProps<{ note: WakeNote; again?: boolean }>(), { again: false })

const emit = defineEmits<{ wakeAgain: [] }>()

const text = computed(() => {
  switch (props.note.kind) {
    case 'woke':
      return props.note.name === undefined ? 'Woke the session' : `Woke ${props.note.name}`
    case 'no-session':
      return 'No session to wake'
    case 'busy':
      return 'Session busy, will see it next'
    case 'too-old':
      return 'Claude Code too old to wake'
  }
})
</script>

<template>
  <span class="wake" :data-kind="note.kind">
    {{ `· ${text}` }}
    <RooButton v-if="again && note.kind === 'no-session'" variant="ghost" size="sm" flush @click="emit('wakeAgain')">Wake again</RooButton>
  </span>
</template>

<style scoped>
.wake {
  color: var(--roo-muted);
  font-size: var(--roo-p-size-12);
  white-space: nowrap;
}
</style>
