<script setup lang="ts">
// The History of one project (F5): what was asked, the agent's note, the commit and branch, and when it was done, newest first,
// with a search box that narrows the rows by their words. It fills the main area under the project chips.
import { computed, ref } from 'vue'
import { RooButton, RooInput, RooTooltip } from '@roo/kit/controls'
import { RooEmpty, RooSkeleton } from '@roo/kit'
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
    <ul v-else class="history-list" :aria-label="`History of ${projectName}`">
      <li v-for="row in rows" :key="row.id" class="history-row">
        <div class="row-main">
          <p class="row-asked">{{ row.asked }}</p>
          <p v-if="row.note !== ''" class="row-note">{{ row.note }}</p>
          <p v-if="row.commit !== '' || row.branch !== ''" class="row-code">
            <span v-if="row.commit !== ''" class="commit">{{ row.commit }}</span>
            <span v-if="row.branch !== ''" class="branch">{{ row.branch }}</span>
          </p>
        </div>
        <RooTooltip :text="row.atText === '' ? 'No date' : row.atText">
          <span class="row-age">{{ row.age }}</span>
        </RooTooltip>
      </li>
    </ul>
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
  margin: 0;
  padding: 0;
  overflow-y: auto;
  list-style: none;
}

.history-row {
  display: flex;
  align-items: flex-start;
  justify-content: space-between;
  gap: var(--roo-space-group);
  padding: var(--roo-space-item) var(--roo-space-group);
  border-block-start: 1px solid var(--roo-border);
}

.row-main {
  display: flex;
  min-width: 0;
  flex: 1 1 auto;
  flex-direction: column;
  gap: var(--roo-p-space-1);
}

.row-asked,
.row-note,
.row-code {
  margin: 0;
}

.row-asked {
  overflow: hidden;
  color: var(--roo-text);
  text-overflow: ellipsis;
  white-space: nowrap;
}

.row-note {
  display: -webkit-box;
  overflow: hidden;
  -webkit-box-orient: vertical;
  -webkit-line-clamp: 2;
  color: var(--roo-muted);
  font-size: var(--roo-p-size-12);
}

.row-code {
  display: flex;
  min-width: 0;
  align-items: center;
  gap: var(--roo-space-item);
  color: var(--roo-muted);
  font-family: var(--roo-font-mono);
  font-size: var(--roo-p-size-12);
}

.commit {
  flex: none;
  padding: 0 var(--roo-p-space-1);
  border: 1px solid var(--roo-border);
  border-radius: var(--roo-p-radius-medium);
}

.branch {
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}

.row-age {
  flex: none;
  white-space: nowrap;
  color: var(--roo-muted);
  font-size: var(--roo-p-size-12);
}
</style>
