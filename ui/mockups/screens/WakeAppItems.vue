<script setup lang="ts">
// The wake line on an item when two Claude apps are open: "Woke Pointroo · Claude Account 2". The rows and the item view
// are the real parts from ui/src (ItemList, ItemDetail), and they draw the real WakeNote, which names the app when the item's
// wake has one (the store only fills it when two or more apps are open).
// Drawn twice, light then dark, the same way FreshSetupReview does it. Keep the shell on Light.
import { RooTooltipProvider } from '@roo/kit/controls'
import ItemDetail from '../../src/parts/ItemDetail.vue'
import ItemList from '../../src/parts/ItemList.vue'
import type { Item } from '../../src/parts/types'
import { projects } from '../data/projects'
import { wakeItemsOneApp, wakeItemsTwoApps } from '../data/wakeApps'

interface Frame {
  key: string
  kind: 'list' | 'detail'
  items: Item[]
}

interface Section {
  id: string
  title: string
  note: string
  frames: Frame[]
}

const sections: Section[] = [
  {
    id: 'two-apps',
    title: 'Two Claude apps open',
    note: 'The wake line names the session, then a middle dot, then the app. The app is never cut. The third row has a long session name: the session name ends in three dots and the app stays whole. The project chip keeps its full width.',
    frames: [{ key: 'list', kind: 'list', items: wakeItemsTwoApps }],
  },
  {
    id: 'detail',
    title: 'The item view, two Claude apps open',
    note: 'The same line next to the project and the time. The second frame has the long session name.',
    frames: [
      { key: 'short', kind: 'detail', items: wakeItemsTwoApps.slice(1, 2) },
      { key: 'long', kind: 'detail', items: wakeItemsTwoApps.slice(2, 3) },
    ],
  },
  {
    id: 'one-app',
    title: 'One Claude app open',
    note: 'No app name. The wake line reads the same as today; a long session name now ends in three dots inside the row.',
    frames: [{ key: 'list', kind: 'list', items: wakeItemsOneApp }],
  },
]

const looks = [
  { name: 'Light', dark: false },
  { name: 'Dark', dark: true },
]

function frameId(section: Section, lookName: string, frame: Frame): string {
  return `wake-${section.id}-${lookName.toLowerCase()}-${frame.key}`
}

</script>

<template>
  <RooTooltipProvider>
    <div class="page">
      <header class="intro">
        <h1 class="page-title">Wake line with the app name</h1>
        <p class="note">Shown only when sessions from two or more Claude apps are open. Light then dark. Keep the Light switch on at the top of this tool.</p>
      </header>

      <section v-for="section in sections" :key="section.id" class="section">
        <h2 class="title">{{ section.title }}</h2>
        <p class="note">{{ section.note }}</p>
        <div class="bands">
          <div v-for="look in looks" :key="look.name" class="band" :class="{ dark: look.dark }" :data-app="look.dark ? 'oneroo' : undefined">
            <span class="band-name">{{ look.name }}</span>
            <div class="band-frames">
              <template v-for="frame in section.frames" :key="frame.key">
                <div :id="frameId(section, look.name, frame)" class="panel" :class="{ detail: frame.kind === 'detail' }">
                  <ItemList v-if="frame.kind === 'list'" :items="frame.items" :projects="projects" />
                  <ItemDetail v-else-if="frame.items[0]" :item="frame.items[0]" :projects="projects" />
                </div>
              </template>
            </div>
          </div>
        </div>
      </section>
    </div>
  </RooTooltipProvider>
</template>

<style scoped>
.page {
  display: flex;
  min-height: 100vh;
  box-sizing: border-box;
  flex-direction: column;
  gap: var(--roo-space-section);
  padding: var(--roo-space-page);
  background: var(--roo-bg);
  color: var(--roo-text);
}

.intro,
.section {
  display: flex;
  flex-direction: column;
  gap: var(--roo-space-item);
}

.page-title {
  margin: 0;
  font-size: var(--roo-p-size-22);
  font-weight: 600;
}

.title {
  margin: 0;
  font-size: var(--roo-p-size-16);
  font-weight: 600;
}

.note {
  margin: 0;
  color: var(--roo-muted);
  font-size: var(--roo-p-size-13);
}

.bands {
  display: flex;
  flex-wrap: wrap;
  align-items: flex-start;
  gap: var(--roo-space-group);
}

.band {
  display: flex;
  flex-direction: column;
  gap: var(--roo-space-item);
  padding: var(--roo-space-group);
  border: 1px solid var(--roo-border);
  border-radius: var(--roo-p-radius-large);
  background: var(--roo-bg);
  color: var(--roo-text);
}

.band-name {
  color: var(--roo-muted);
  font-size: var(--roo-p-size-12);
  font-weight: 600;
}

.band-frames {
  display: flex;
  align-items: flex-start;
  gap: var(--roo-space-group);
}

.panel {
  width: 560px;
  max-width: 100%;
}

.detail {
  width: 480px;
}

</style>
