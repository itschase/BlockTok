import { readFile, writeFile } from 'node:fs/promises'
import { pathToFileURL } from 'node:url'

export const countSource = 'https://apps.itschase.workers.dev/blocktok/blacklist-count.json'
const countFile = new URL('../docs/blacklist-count.json', import.meta.url)
const badgeFile = new URL('../docs/blacklist-count.svg', import.meta.url)
const height = 28
const leftWidth = 86

export function validateCount(payload) {
  if (!payload || !Number.isSafeInteger(payload.count) || payload.count < 0) {
    throw new Error('Blacklist snapshot does not contain a nonnegative safe-integer count')
  }
  return payload.count
}

export function renderBadge(count) {
  if (count !== null) validateCount({count})
  const label = count === null ? '—' : new Intl.NumberFormat('en-US').format(count)
  const rightWidth = Math.max(38, 22 + 9 * label.length)
  const width = leftWidth + rightWidth
  const description = count === null ? 'Blacklist count unavailable' : 'Blacklist: '+label+' unique accounts'
  return [
    '<svg xmlns="http://www.w3.org/2000/svg" width="'+width+'" height="'+height+'" viewBox="0 0 '+width+' '+height+'" role="img" aria-label="'+description+'">',
    '  <title>'+description+'</title>',
    '  <path fill="#afafaf" d="M0 0h'+leftWidth+'v'+height+'H0z"/>',
    '  <path fill="#454545" d="M'+leftWidth+' 0h'+rightWidth+'v'+height+'H'+leftWidth+'z"/>',
    '  <g text-anchor="middle" dominant-baseline="central" font-family="Verdana,Geneva,DejaVu Sans,sans-serif" font-weight="700">',
    '    <text x="'+leftWidth/2+'" y="14" fill="#242424" font-size="7.5pt" letter-spacing="1">BLACKLIST</text>',
    '    <text x="'+(leftWidth + rightWidth/2)+'" y="14" fill="#fff" font-size="9.5pt">'+label+'</text>',
    '  </g>',
    '</svg>',
    '',
  ].join('\n')
}

export async function syncBlacklistBadge({fetcher=fetch, jsonFile=countFile, svgFile=badgeFile}={}) {
  const response = await fetcher(countSource, {
    headers:{accept:'application/json'},
    redirect:'error',
    signal:AbortSignal.timeout(15000),
  })
  if (!response.ok) throw new Error('Blacklist count source returned HTTP '+response.status)
  const count = validateCount(await response.json())
  const previous = JSON.parse(await readFile(jsonFile, 'utf8'))
  if (previous.count === count) return {count, changed:false}

  // Publish both files in the same Git commit. Only the count crosses the
  // publication boundary; never copy arbitrary response keys or metadata.
  await writeFile(svgFile, renderBadge(count), 'utf8')
  await writeFile(jsonFile, JSON.stringify({count}, null, 2)+'\n', 'utf8')
  return {count, changed:true}
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  const result = await syncBlacklistBadge()
  console.log(result.changed ? 'Prepared refreshed blacklist badge.' : 'Blacklist count unchanged.')
}
