import { describe, expect, it } from 'vitest'
import historyViewSource from './parts/HistoryView.vue?raw'
import itemDetailSource from './parts/ItemDetail.vue?raw'
import itemListSource from './parts/ItemList.vue?raw'
import mainWindowSource from './parts/MainWindow.vue?raw'
import settingsScreenSource from './parts/SettingsScreen.vue?raw'
import statusBannerSource from './parts/StatusBanner.vue?raw'
import { toastToneFor } from './parts/words'

function templateOf(source: string): string {
  return /<template>([\s\S]*)<\/template>\s*<style/.exec(source)?.[1] ?? ''
}

describe('the toast tone names', () => {
  it('it_maps_the_app_tone_names_to_the_kit_status_tones', () => {
    expect(toastToneFor('ok')).toBe('success')
    expect(toastToneFor('warn')).toBe('warning')
    expect(toastToneFor('muted')).toBe('info')
  })
})

describe('the queue row', () => {
  it('it_draws_a_row_as_a_kit_list_row_with_the_selected_prop_and_keeps_data_fresh', () => {
    const template = templateOf(itemListSource)

    expect(template).toContain('<RooListRow')
    expect(template).toContain(':selected="item.id === selectedId"')
    expect(template).toContain(':data-fresh=')
    expect(itemListSource).not.toContain('outline: 2px solid')
  })
})

describe('the recording detail', () => {
  it('it_shows_the_selected_crop_and_frame_as_the_kit_selection_fill_not_a_ring', () => {
    expect(itemDetailSource).toContain("'roo-selected-row': index === shotIndex")
    expect(itemDetailSource).toContain("'roo-selected-row': frame === enlargedFrame")
    expect(itemDetailSource).not.toContain('accent-ring')
  })

  it('it_draws_the_agent_note_as_a_success_alert', () => {
    expect(templateOf(itemDetailSource)).toMatch(/<RooAlert v-if="item.note" tone="success">/)
  })

  it('it_keeps_the_whole_recording_in_a_collapsible_section_that_remembers_its_state', () => {
    const template = templateOf(itemDetailSource)
    const tag = /<RooSection\b[^>]*>/.exec(template)?.[0] ?? ''

    expect(tag).toContain('title="The whole recording"')
    expect(tag).toContain('storage-key="whole-recording"')
    expect(tag).toContain(':default-open="false"')
    expect(template).not.toContain('>Hide<')
  })

  it('it_uses_no_size_of_16px_or_more_and_no_fixed_size_in_the_section', () => {
    expect(itemDetailSource).not.toMatch(/--roo-p-size-(1[6-9]|[2-9]\d)/)
  })
})

describe('settings', () => {
  it('it_puts_more_settings_in_a_section_that_starts_closed_and_is_remembered', () => {
    const template = templateOf(settingsScreenSource)
    const tag = /<RooSection\b[^>]*>/.exec(template)?.[0] ?? ''

    expect(tag).toContain('title="More settings"')
    expect(tag).toContain('storage-key="more-settings"')
    expect(tag).toContain(':default-open="false"')
  })

  it('it_draws_the_header_with_the_kit_page_header_and_the_log_with_the_kit_code_block', () => {
    const template = templateOf(settingsScreenSource)

    expect(template).toContain('<RooPageHeader')
    expect(template).toContain('label="Back"')
    expect(template).toContain('<RooCodeBlock')
  })
})

describe('the banner and the history', () => {
  it('it_names_the_banner_kinds_warning_danger_and_info', () => {
    expect(statusBannerSource).toContain("'warning'")
    expect(statusBannerSource).toContain("'danger'")
    expect(statusBannerSource).not.toContain("'warn'")
    expect(statusBannerSource).not.toContain("'error'")
  })

  it('it_draws_a_history_row_as_a_kit_record_row_with_commit_and_branch_as_meta_items', () => {
    const template = templateOf(historyViewSource)

    expect(template).toContain('<RooRecordList')
    expect(template).toContain('<RooRecordRow')
    expect(template).toMatch(/<RooRecordMetaItem v-if="row.commit !== ''" kind="id">/)
    expect(template).toMatch(/<RooRecordMetaItem v-if="row.branch !== ''" kind="culprit">/)
  })

  it('it_dims_the_chip_counts_with_the_muted_colour_not_an_opacity', () => {
    const rule = /\.chip-count\s*\{([^}]*)\}/.exec(mainWindowSource)?.[1] ?? ''

    expect(rule).toContain('color: var(--roo-muted)')
    expect(rule).not.toContain('opacity')
  })
})
