<script setup lang="ts">
// F5: the History of one project in the real main window. Three frames: the list, a project with nothing done, and a search with no match.
import HistoryLiveFrame from '../parts/HistoryLiveFrame.vue'
import Stage from '../parts/Stage.vue'
import { historySamples } from '../data/history'

const tinkerooItems = historySamples().filter((item) => item.project === 'Tinkeroo')
</script>

<template>
  <Stage>
    <div class="frames">
      <HistoryLiveFrame :items="tinkerooItems" />
      <HistoryLiveFrame :items="[]" />
      <HistoryLiveFrame :items="tinkerooItems" query="zebra" />
    </div>
  </Stage>
</template>

<style scoped>
.frames {
  display: flex;
  flex-direction: column;
  gap: var(--roo-space-section);
}
</style>
