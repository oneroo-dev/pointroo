<script setup lang="ts">
// The History of one project (F5): what was asked, the agent's note, the commit and branch, and when it was done, newest first,
// with a search box that narrows the rows by their words. It fills the main area under the project chips.
import { computed, ref } from 'vue'
import { RooButton, RooInput } from '@roo/kit/controls'
import { RooEmpty, RooSkeleton } from '@roo/kit'
import { RooRecordList, RooRecordMetaItem, RooRecordRow } from '@roo/kit/data'
import type { BridgeItem } from '../types'
import { historyRows } from './history'

const props = withDefaults(defineProps<{ projectName: string; items: BridgeItem[]; loading?: boolean; initialQuery?: string }>(), { loading: false, initialQuery: '' })

const query = ref(props.initialQuery)
const rows = computed(() => historyRows(props.items, query.value, new Date()))
const countText = computed(() => `${rows.value.length} ${rows.value.length === 1 ? 'item' : 'items'}`)
</script>

<template>
  <div class="history">
    <div class="history-bar">
      <RooInput v-model="query" class="history-search" type="search" size="md" :aria-label="`Search the history of ${projectName}`" placeholder="Search this history" />
      <span v-if="!loading && items.length > 0" class="history-count">{{ countText }}</span>
    </div>

    <div v-if="loading" class="history-placeholder"><RooSkeleton row :rows="5" /></div>
    <div v-else-if="items.length === 0" class="history-empty">
      <RooEmpty filtered title="Nothing done here yet" :description="`Finished recordings for ${projectName} show up here.`" icon="check" />
    </div>
    <div v-else-if="rows.length === 0" class="history-empty">
      <RooEmpty filtered :title="`Nothing matches &quot;${query.trim()}&quot;`">
        <RooButton variant="secondary" size="sm" @click="query = ''">Clear search</RooButton>
      </RooEmpty>
    </div>
    <RooRecordList v-else class="history-list" :aria-label="`History of ${projectName}`">
      <RooRecordRow v-for="row in rows" :key="row.id" :title="row.asked">
        <template #meta>
          <RooRecordMetaItem v-if="row.note !== ''" kind="text">{{ row.note }}</RooRecordMetaItem>
          <RooRecordMetaItem v-if="row.commit !== ''" kind="id">{{ row.commit }}</RooRecordMetaItem>
          <RooRecordMetaItem v-if="row.branch !== ''" kind="culprit">{{ row.branch }}</RooRecordMetaItem>
          <RooRecordMetaItem kind="text" :shrink="false" :title="row.atText === '' ? 'No date' : row.atText">{{ row.age }}</RooRecordMetaItem>
        </template>
      </RooRecordRow>
    </RooRecordList>
  </div>
</template>

<style scoped>
.history {
  display: flex;
  height: 100%;
  min-height: 0;
  flex-direction: column;
}

.history-bar {
  display: flex;
  flex: none;
  align-items: center;
  justify-content: space-between;
  gap: var(--roo-space-group);
  padding: var(--roo-space-group);
}

.history-search {
  width: 280px;
  max-width: 100%;
}

.history-count {
  white-space: nowrap;
  color: var(--roo-muted);
  font-size: var(--roo-p-size-12);
}

.history-placeholder {
  padding-inline: var(--roo-space-group);
}

.history-empty {
  display: flex;
  flex: 1 1 auto;
  align-items: center;
  justify-content: center;
  padding: var(--roo-space-group);
}

.history-list {
  min-height: 0;
  flex: 1 1 auto;
  overflow-y: auto;
}
</style>
