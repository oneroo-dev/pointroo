<script setup lang="ts">
// A review frame round the real main window part (src/parts/MainWindow.vue) with one project chosen and its History open.
// The items are the made-up done items of data/history.ts; the window sorts and searches them itself.
import { ref } from 'vue'
import MainWindow from '../../src/parts/MainWindow.vue'
import type { MainTab } from '../../src/parts/types'
import type { BridgeItem } from '../../src/types'
import TrafficLights from './TrafficLights.vue'
import { projects } from '../data/projects'
import { nowCount, doneCount, nowItems } from '../data/items'

const props = withDefaults(defineProps<{ width?: number; height?: number; items: BridgeItem[]; query?: string; loading?: boolean }>(), {
  width: 960,
  height: 520,
  query: '',
  loading: false,
})

const tab = ref<MainTab>('now')
const filter = ref('tinkeroo')
const historyOpen = ref(true)
</script>

<template>
  <div class="frame" :style="{ width: `${width}px`, height: `${height}px` }">
    <TrafficLights class="frame-lights" />
    <MainWindow
      v-model:tab="tab"
      v-model:filter="filter"
      v-model:history-open="historyOpen"
      :width="width"
      :projects="projects"
      :items="nowItems"
      :now-count="nowCount"
      :done-count="doneCount"
      :history-items="props.items"
      :history-loading="loading"
      :history-query="query"
    />
  </div>
</template>

<style scoped>
.frame {
  position: relative;
  flex: none;
  overflow: hidden;
  border: 1px solid var(--roo-border);
  border-radius: var(--roo-p-radius-card);
  background: var(--roo-surface);
}

.frame-lights {
  position: absolute;
  z-index: 5;
  inset-block-start: 16px;
  inset-inline-start: var(--roo-space-group);
}
</style>
