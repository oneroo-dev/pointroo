import { describe, expect, it } from 'vitest'
import projectMenuSource from './parts/ProjectMenu.vue?raw'

describe('project menu', () => {
  it('it_shows_the_full_project_name_in_a_title_attribute', () => {
    const template = /<template>([\s\S]*?)<\/template>\s*<style/.exec(projectMenuSource)?.[1] ?? ''
    const chipTag = /<RooChip\b[^>]*>/.exec(template)?.[0] ?? ''
    const nameTag = /<span class="project-name"[^>]*>/.exec(template)?.[0] ?? ''

    expect(chipTag).toContain(':title="name"')
    expect(nameTag).toContain(':title="name"')
  })

  it('it_keeps_the_name_and_the_chevron_inside_one_flex_label', () => {
    const template = /<template>([\s\S]*?)<\/template>\s*<style/.exec(projectMenuSource)?.[1] ?? ''
    const label = /<span class="project-label">([\s\S]*?)<\/span>\s*<\/RooChip>/.exec(template)?.[1] ?? ''
    const labelRule = /\.project-label\s*\{([^}]*)\}/.exec(projectMenuSource)?.[1] ?? ''

    expect(label).toContain('class="project-name"')
    expect(label).toContain('<RooIcon')
    expect(labelRule).toMatch(/display:\s*flex/)
    expect(labelRule).toMatch(/min-width:\s*0/)
  })

  it('it_chooses_the_project_in_a_radio_group_with_the_folder_as_description', () => {
    const template = /<template>([\s\S]*?)<\/template>\s*<style/.exec(projectMenuSource)?.[1] ?? ''
    const items = template.match(/<RooMenuItem\b[^>]*>/g) ?? []

    expect(template).toContain('<RooMenuRadioGroup')
    expect(template).not.toContain(':checked=')
    expect(items.length).toBeGreaterThan(0)
    for (const item of items) {
      expect(item).toContain(':value="project.id"')
      expect(item).toContain(':description="project.folder"')
    }
  })

  it('it_splits_listening_projects_from_the_others_with_menu_labels', () => {
    const template = /<template>([\s\S]*?)<\/template>\s*<style/.exec(projectMenuSource)?.[1] ?? ''

    expect(template).toContain('<RooMenuLabel')
    expect(template).toContain('listeningChoices')
    expect(template).toContain('otherChoices')
  })

  it('it_truncates_a_long_project_name_with_an_ellipsis', () => {
    const rule = /\.project-name\s*\{([^}]*)\}/.exec(projectMenuSource)?.[1] ?? ''

    expect(rule).toMatch(/text-overflow:\s*ellipsis/)
    expect(rule).toMatch(/overflow:\s*hidden/)
    expect(rule).toMatch(/min-width:\s*0/)
  })
})
