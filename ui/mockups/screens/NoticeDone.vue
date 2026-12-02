<script setup lang="ts">
import { RooToast } from '@roo/kit'
import Stage from '../parts/Stage.vue'
</script>

<template>
  <Stage>
    <RooToast title="Tinkeroo is done" message="Moved Delete left." tone="success" undo undo-label="Reply" action-label="Looks good" :count="2" :width="400" />
  </Stage>
</template>
