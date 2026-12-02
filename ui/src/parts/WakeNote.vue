<script setup lang="ts">
// One small line next to "Sent to X": what the wake did for this recording.
// With two Claude apps open it reads "Woke Pointroo · Claude Account 2": the session name may shrink and ends in three dots,
// the app is never cut. The whole text is in the title, so a cut name can still be read. Without an app it reads as before.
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

const appShown = computed(() => (props.note.kind === 'woke' && props.note.name !== undefined ? props.note.app : undefined))
const fullText = computed(() => (appShown.value === undefined ? text.value : `${text.value} · ${appShown.value}`))
</script>

<template>
  <span class="wake" :data-kind="note.kind" :title="fullText">
    <span class="wake-name">{{ `· ${text}` }}</span>
    <span v-if="appShown !== undefined" class="wake-app">{{ ` · ${appShown}` }}</span>
    <RooButton v-if="again && note.kind === 'no-session'" variant="ghost" size="sm" flush @click="emit('wakeAgain')">Wake again</RooButton>
  </span>
</template>

<style scoped>
.wake {
  display: flex;
  min-width: 0;
  align-items: center;
  color: var(--roo-muted);
  font-size: var(--roo-p-size-12);
  white-space: nowrap;
}

.wake-name {
  min-width: 0;
  overflow: hidden;
  text-overflow: ellipsis;
}

.wake-app {
  flex: none;
  white-space: pre;
}

/* In a flex row the old inline space is gone, and the kit's flush button only pulls its edge in (a negative margin, no gap),
   so it would reach into the text. The kit has no gap for it yet, so this stays, with a kit spacing token. */
.wake :deep(.roo-button[data-flush]) {
  flex: none;
  margin-inline-start: var(--roo-p-space-1);
}
</style>
