<script setup lang="ts">
// Settings, the Wake group, when two Claude apps are open: the session list tells two "Pointroo" sessions apart by the app,
// and the Last line names the app too. The group is the real part (src/parts/WakeSettings.vue) with sample data. Next to
// it the same choices are drawn open in the kit listbox, inside the mockup floating surface, at the width of the picker.
// Drawn twice, light then dark, the same way FreshSetupReview does it. Keep the shell on Light.
import { RooListbox, RooTooltipProvider } from '@roo/kit/controls'
import WakeSettings from '../../src/parts/WakeSettings.vue'
import FloatingSurface from '../parts/FloatingSurface.vue'
import { pickerOptions, wakeSettingsOneApp, wakeSettingsTwoApps, wakeSettingsTwoAppsLongLast } from '../data/wakeApps'

const sections = [
  {
    id: 'two-apps',
    title: 'Two Claude apps open',
    note: 'Each session is its name, a middle dot, then its app. The two Pointroo sessions are told apart by the app. The Last line names the app too. The Transit row has a long session name: only the session name is shortened (18 characters at most), so the app is always whole, in the picker and in the open list.',
    settings: wakeSettingsTwoApps,
    listFor: 'Pointroo',
    picked: 'pointroo-account-2',
  },
  {
    id: 'long-last',
    title: 'Two Claude apps open, a long name in the Last line',
    note: 'The Last line uses the same shortened session name, with the app whole. If it is still too long it goes on to a second line; it does not push the row wider.',
    settings: wakeSettingsTwoAppsLongLast,
    listFor: undefined,
    picked: undefined,
  },
  {
    id: 'one-app',
    title: 'One Claude app open',
    note: 'No app name anywhere. The labels and the Last line are the same as today.',
    settings: wakeSettingsOneApp,
    listFor: 'Pointroo',
    picked: 'pointroo-main',
  },
]

const looks = [
  { name: 'Light', dark: false },
  { name: 'Dark', dark: true },
]
</script>

<template>
  <RooTooltipProvider>
    <div class="page">
      <header class="intro">
        <h1 class="page-title">Settings, Wake: sessions with the app name</h1>
        <p class="note">The app name shows only when sessions from two or more Claude apps are open. Light then dark. Keep the Light switch on at the top of this tool.</p>
      </header>

      <section v-for="section in sections" :key="section.id" class="section">
        <h2 class="title">{{ section.title }}</h2>
        <p class="note">{{ section.note }}</p>
        <div class="bands">
          <div v-for="look in looks" :key="look.name" class="band" :class="{ dark: look.dark }" :data-app="look.dark ? 'oneroo' : undefined">
            <span class="band-name">{{ look.name }}</span>
            <div class="band-frames">
              <div class="panel"><WakeSettings :settings="section.settings" /></div>
              <div v-if="section.listFor !== undefined" class="open-list">
                <span class="band-name">{{ `The session list for ${section.listFor}, open` }}</span>
                <FloatingSurface class="open-list-surface">
                  <RooListbox :model-value="section.picked" :options="pickerOptions(section.settings)" :label="`Session for ${section.listFor}`" />
                </FloatingSurface>
              </div>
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

.open-list {
  display: flex;
  flex: none;
  flex-direction: column;
  gap: var(--roo-space-item);
}

/* The picker column of a settings row is 280 wide at most; the open list is drawn at that width. */
.open-list-surface {
  width: 280px;
  box-sizing: border-box;
}
</style>
