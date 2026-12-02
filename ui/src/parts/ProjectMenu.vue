<script setup lang="ts">
// The project name in a small kit chip with a chevron. A click opens a menu of the projects (listening ones first under their own label, the current one
// chosen in a radio group, each row with its folder under the name); a pick raises `pick` with the project id. The screen that holds it decides what a pick does (send or move).
import { computed, ref } from 'vue'
import { RooChip, RooIcon } from '@roo/kit'
import { RooMenu, RooMenuItem, RooMenuLabel, RooMenuRadioGroup } from '@roo/kit/overlays'
import { orderProjects } from './projects'
import type { Project } from './types'

const props = withDefaults(defineProps<{ name: string; projects: Project[]; currentId?: string | undefined }>(), { currentId: undefined })

const emit = defineEmits<{ pick: [projectId: string] }>()

const open = ref(false)
const choices = computed(() => orderProjects(props.projects))
const listeningChoices = computed(() => choices.value.filter((project) => project.listening))
const otherChoices = computed(() => choices.value.filter((project) => !project.listening))

// The kit's `value` on a menu row is the radio value, so the trailing word goes in `hint`.
function hintFor(project: Project): string {
  return project.listening ? 'listening' : project.sessionOpen === true ? 'open' : ''
}

function onSelect(projectId: string): void {
  if (projectId !== props.currentId) emit('pick', projectId)
}
</script>

<template>
  <RooMenu v-model:open="open" align="start">
    <template #trigger>
      <RooChip interactive size="small" tone="neutral" class="project-menu" :aria-label="`${name}. Choose a project`" :title="name" @click.stop>
        <span class="project-label">
          <span class="project-name" :title="name">{{ name }}</span>
          <RooIcon class="project-chevron" name="chevron-down" :size="12" />
        </span>
      </RooChip>
    </template>
    <RooMenuLabel v-if="listeningChoices.length > 0 && otherChoices.length > 0" muted>Listening</RooMenuLabel>
    <RooMenuRadioGroup :model-value="currentId ?? ''">
      <RooMenuItem v-for="project in listeningChoices" :key="project.id" :value="project.id" :description="project.folder" :hint="hintFor(project)" @select="onSelect(project.id)">{{ project.name }}</RooMenuItem>
    </RooMenuRadioGroup>
    <RooMenuLabel v-if="listeningChoices.length > 0 && otherChoices.length > 0" muted>Other projects</RooMenuLabel>
    <RooMenuRadioGroup :model-value="currentId ?? ''">
      <RooMenuItem v-for="project in otherChoices" :key="project.id" :value="project.id" :description="project.folder" :hint="hintFor(project)" @select="onSelect(project.id)">{{ project.name }}</RooMenuItem>
    </RooMenuRadioGroup>
  </RooMenu>
</template>

<style scoped>
.project-menu {
  min-width: 0;
  max-width: 100%;
  flex: 0 1 auto;
}

.project-label {
  display: flex;
  align-items: center;
  gap: var(--roo-space-item);
  min-width: 0;
  max-width: 100%;
}

.project-chevron {
  flex: none;
}

.project-name {
  flex: 0 1 auto;
  min-width: 0;
  overflow: hidden;
  white-space: nowrap;
  text-overflow: ellipsis;
}
</style>
