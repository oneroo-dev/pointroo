<script setup lang="ts">
// F3 draw on screen, design only. Three panels: marks drawn while recording, the pill hint while the key is held,
// and the crop the agent gets with the marks burned in. The page is made of plain divs with sample words, no real data.
// The mark colour is Pointroo gold, the app token --p-gold (src/tokens.css). The mockups shell loads only the kit css, so this screen imports it.
import '../../src/tokens.css'
import RecordingPill from '../parts/RecordingPill.vue'
import FloatingSurface from '../parts/FloatingSurface.vue'
import Stage from '../parts/Stage.vue'

const circlePath = 'M 226 139 C 252 132 290 138 294 158 C 297 180 262 190 232 186 C 200 182 180 166 190 150 C 197 141 214 136 240 135 C 252 135 260 137 266 139'
const arrowPath = 'M 70 134 C 74 120 78 106 82 96'
const cropCirclePath = 'M 236 24 C 268 18 306 26 310 52 C 313 80 272 92 240 88 C 206 84 190 62 202 44 C 210 31 228 25 254 24 C 264 24 270 26 274 28'
const arrowHeadPath = 'M 71 108 L 82 94 L 90 110'
</script>

<template>
  <Stage>
    <div class="panels">
      <section class="panel" aria-label="Marks drawn while recording">
        <h2 class="panel-title">1. Marks while recording</h2>
        <div class="screen">
          <div class="page" aria-hidden="true">
            <div class="page-bar">Sample app</div>
            <div class="page-body">
              <div class="page-label">Email</div>
              <div class="page-field" />
              <div class="page-label">Name</div>
              <div class="page-field" />
              <div class="page-actions">
                <span class="page-button page-button-quiet">Cancel</span>
                <span class="page-button">Save changes</span>
              </div>
            </div>
          </div>
          <svg class="marks" viewBox="0 0 340 220" aria-label="A circle round Save changes and an arrow to the Email field">
            <g class="mark-outline"><path :d="circlePath" /><path :d="arrowPath" /><path :d="arrowHeadPath" /></g>
            <g class="mark-line"><path :d="circlePath" /><path :d="arrowPath" /><path :d="arrowHeadPath" /></g>
          </svg>
          <div class="pill-slot"><RecordingPill phase="recording" /></div>
        </div>
        <p class="panel-note">Gold marks on a clear overlay. They fade about 4 seconds after you let go.</p>
      </section>

      <section class="panel" aria-label="Pill hint while the key is held">
        <h2 class="panel-title">2. Key held (Option)</h2>
        <div class="screen">
          <div class="page" aria-hidden="true">
            <div class="page-bar">Sample app</div>
            <div class="page-body">
              <div class="page-label">Email</div>
              <div class="page-field" />
              <div class="page-label">Name</div>
              <div class="page-field" />
              <div class="page-actions">
                <span class="page-button page-button-quiet">Cancel</span>
                <span class="page-button">Save changes</span>
              </div>
            </div>
          </div>
          <svg class="marks" viewBox="0 0 340 220" aria-label="A circle being drawn round Save changes">
            <g class="mark-outline"><path :d="circlePath" /></g>
            <g class="mark-line"><path :d="circlePath" /></g>
          </svg>
          <div class="pill-slot">
            <FloatingSurface class="hint" role="status" aria-label="Drawing">
              <span class="hint-dot" />
              <span class="hint-text">Drawing - let go to keep</span>
              <span class="hint-spacer" />
              <span class="hint-key">Option Z undo</span>
            </FloatingSurface>
          </div>
        </div>
        <p class="panel-note">The pill swaps its text while the key is down. The page under the mouse gets no click.</p>
      </section>

      <section class="panel" aria-label="The crop the agent gets">
        <h2 class="panel-title">3. The crop the agent gets</h2>
        <div class="crop">
          <div class="crop-page" aria-hidden="true">
            <div class="page-actions crop-actions">
              <span class="page-button page-button-quiet">Cancel</span>
              <span class="page-button">Save changes</span>
            </div>
          </div>
          <svg class="crop-marks" viewBox="0 0 340 120" aria-label="Crop with the circle burned in">
            <g class="mark-outline"><path :d="cropCirclePath" /></g>
            <g class="mark-line"><path :d="cropCirclePath" /></g>
          </svg>
        </div>
        <p class="item-text">circled: "Save changes" button<br>arrow to: "Email" field</p>
        <p class="panel-note">Marks are burned into every crop they touch. The item text names what was marked.</p>
      </section>
    </div>
  </Stage>
</template>

<style scoped>
.panels {
  display: flex;
  flex-wrap: wrap;
  gap: var(--roo-space-section);
}

.panel {
  display: flex;
  width: 340px;
  flex-direction: column;
  gap: var(--roo-space-item);
}

.panel-title {
  margin: 0;
  font-size: var(--roo-p-size-13);
  font-weight: 600;
}

.panel-note {
  margin: 0;
  color: var(--roo-muted);
  font-size: var(--roo-p-size-12);
}

.screen {
  position: relative;
  width: 340px;
  height: 220px;
  overflow: hidden;
  border: 1px solid var(--roo-border);
  border-radius: var(--roo-p-radius-card);
  background: var(--roo-bg);
}

.page {
  position: absolute;
  inset: 0;
  background: var(--roo-surface);
}

.page-bar {
  height: 24px;
  padding-inline: var(--roo-space-group);
  line-height: 24px;
  border-bottom: 1px solid var(--roo-border);
  color: var(--roo-muted);
  font-size: var(--roo-p-size-12);
}

.page-body {
  display: flex;
  flex-direction: column;
  gap: var(--roo-space-item);
  padding: var(--roo-space-group) var(--roo-p-space-14) var(--roo-space-group) var(--roo-space-group);
}

.page-label {
  color: var(--roo-muted);
  font-size: var(--roo-p-size-12);
}

.page-field {
  height: 24px;
  border: 1px solid var(--roo-border);
  border-radius: var(--roo-p-radius-card);
  background: var(--roo-bg);
}

.page-actions {
  display: flex;
  justify-content: flex-end;
  gap: var(--roo-space-item);
  margin-top: var(--roo-space-item);
}

.page-button {
  padding: var(--roo-p-space-1) var(--roo-p-space-3);
  border: 1px solid var(--roo-border);
  border-radius: var(--roo-p-radius-card);
  background: var(--roo-text);
  color: var(--roo-bg);
  font-size: var(--roo-p-size-12);
  white-space: nowrap;
}

.page-button-quiet {
  background: transparent;
  color: var(--roo-text);
}

.marks,
.crop-marks {
  position: absolute;
  inset: 0;
  width: 100%;
  height: 100%;
}

.mark-outline path,
.mark-line path {
  fill: none;
  stroke-linecap: round;
  stroke-linejoin: round;
}

.mark-outline path {
  stroke: var(--roo-p-graphite);
  stroke-opacity: 0.35;
  stroke-width: 5;
}

.mark-line path {
  stroke: var(--p-gold);
  stroke-width: 3;
}

.pill-slot {
  position: absolute;
  right: 0;
  bottom: 12px;
  left: 0;
  display: flex;
  justify-content: center;
  transform: scale(0.8);
  transform-origin: bottom center;
}

.hint {
  display: flex;
  width: 360px;
  height: 56px;
  box-sizing: border-box;
  align-items: center;
  gap: var(--roo-space-item);
  padding-inline: var(--roo-space-group);
  font-size: var(--roo-p-size-13);
}

.hint-dot {
  width: 8px;
  height: 8px;
  border-radius: var(--roo-p-radius-pill);
  background: var(--p-gold);
}

.hint-text {
  white-space: nowrap;
}

.hint-spacer {
  flex: 1 1 auto;
}

.hint-key {
  color: var(--roo-muted);
  font-size: var(--roo-p-size-12);
  white-space: nowrap;
}

.crop {
  position: relative;
  width: 340px;
  height: 120px;
  overflow: hidden;
  border: 1px solid var(--roo-border);
  border-radius: var(--roo-p-radius-card);
  background: var(--roo-surface);
}

.crop-page {
  position: absolute;
  inset: 0;
  padding: var(--roo-p-space-12) var(--roo-p-space-10) var(--roo-space-group) var(--roo-space-group);
}

.crop-actions {
  margin-top: 0;
}

.item-text {
  margin: 0;
  font-family: ui-monospace, monospace;
  font-size: var(--roo-p-size-12);
}
</style>
