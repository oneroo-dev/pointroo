<script setup lang="ts">
import FloatPill from '../../src/parts/FloatPill.vue'
import Stage from '../parts/Stage.vue'
import { recordingSample } from '../data/pill'
// The drawing dot is Pointroo gold (src/tokens.css); the mockups shell loads only the kit css.
import '../../src/tokens.css'
</script>

<template>
  <Stage><FloatPill phase="recording" :elapsed="recordingSample.elapsed" :points="recordingSample.points" :drawing="true" /></Stage>
</template>
