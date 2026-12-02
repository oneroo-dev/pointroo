<script setup lang="ts">
// A hint the app shows in a toast (no project, speech download failed on macOS 26 or speech not set up on macOS 14 and 15, port moved). The app shows it where toasts go; the
// mockups draw it in place.
import { RooToast } from '@roo/kit'
import type { HintView } from './types'
import { toastToneFor } from './words'

defineProps<{ hint: HintView }>()

const emit = defineEmits<{ action: []; dismiss: [] }>()
</script>

<template>
  <RooToast :tone="toastToneFor(hint.tone)" :message="hint.message" :action-label="hint.actionLabel ?? ''" @action="emit('action')" @dismiss="emit('dismiss')" />
</template>
