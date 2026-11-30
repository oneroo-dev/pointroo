// Made-up done items for the History view (F5): two projects, some with a commit and a branch, some without. Times are counted
// back from now so the ages always read well.
import type { BridgeItem } from '../../src/types'

const minute = 60000

function doneItem(id: string, project: string, minutesAgo: number, said: string, note: string | undefined, commit?: string, branch?: string): BridgeItem {
  const at = new Date(Date.now() - minutesAgo * minute).toISOString()
  return {
    id,
    session: 'sample',
    n: 1,
    title: said,
    body: `Said (0:00 to 0:05): "${said}"`,
    crops: [],
    cropURLs: [],
    status: 'done',
    alsoSaid: [],
    at,
    doneAt: at,
    by: 'Claude Code',
    project,
    said,
    ...(note === undefined ? {} : { note }),
    ...(commit === undefined ? {} : { commit }),
    ...(branch === undefined ? {} : { branch }),
  }
}

export function historySamples(): BridgeItem[] {
  return [
    doneItem('h1', 'Tinkeroo', 95, 'The delete button is next to save, move it away.', 'Moved Delete to the right edge and made it red. Save stays on the left.', '4f2a9c1e07b3', 'tinkeroo/settings-delete'),
    doneItem('h2', 'Tinkeroo', 300, 'Round the corners on the overview cards.', 'Cards now use the medium radius, like the rest of the overview.', 'b81d3e5a92c4', 'tinkeroo/card-corners'),
    doneItem('h3', 'Tinkeroo', 1500, 'The sidebar is too wide, make it a bit narrower.', 'Set the sidebar to 200 wide and kept the labels on one line.', '0c97ae3d11f8', 'main'),
    doneItem('h4', 'Tinkeroo', 4400, 'Show the last synced time under the title.', 'Added a small muted line with the time. No code change needed in the API.'),
    doneItem('h5', 'Tinkeroo', 9000, 'This label is cut off at the end, show all of it.', undefined, '7ad40b6cc2e9', 'tinkeroo/label-fix'),
    doneItem('h6', 'Pointroo', 40, 'The pill hides behind the menu bar, move it down a little.', 'Moved the pill 8 points down so it clears the menu bar on every screen.', 'e5b2170fd8a6', 'pointroo/pill-position'),
    doneItem('h7', 'Pointroo', 2900, 'The date in the row is wrong, it should say today.', 'Used a relative date in the row subtitle.', '91c6d4a0be35', 'pointroo/relative-date'),
    doneItem('h8', 'Pointroo', 7200, 'Make the empty list say what to do next.', 'The empty state now tells you to press Control twice, then point and talk.'),
  ]
}
