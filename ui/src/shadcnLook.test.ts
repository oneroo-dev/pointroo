import { describe, expect, it } from 'vitest'
import indexHtml from '../index.html?raw'

describe('shadcn look', () => {
  it('it_keeps_the_desktop_app_on_the_shadcn_look_without_depth', () => {
    const htmlTag = /<html\b[^>]*>/i.exec(indexHtml)?.[0] ?? ''

    expect(htmlTag).toMatch(/\sdata-look="shadcn"/)
  })

  it('it_never_turns_on_the_3d_depth_look', () => {
    const htmlTag = /<html\b[^>]*>/i.exec(indexHtml)?.[0] ?? ''

    expect(htmlTag).not.toMatch(/data-look="shadcn-3d"/)
    expect(htmlTag).toMatch(/\sdata-look=/)
  })
})
