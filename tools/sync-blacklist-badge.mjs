import { readFile, writeFile } from 'node:fs/promises'
import { pathToFileURL } from 'node:url'

export const countSource = 'https://apps.itschase.workers.dev/blocktok/blacklist-count.json'
const countFile = new URL('../docs/blacklist-count.json', import.meta.url)
const badgeFile = new URL('../docs/blacklist-count.svg', import.meta.url)
const height = 28
const iconSpan = 20
const leftWidth = 90.25 + iconSpan
const labelColor = "#242424"

export function validateCount(payload) {
  if (!payload || !Number.isSafeInteger(payload.count) || payload.count < 0) {
    throw new Error('Blacklist snapshot does not contain a nonnegative safe-integer count')
  }
  return payload.count
}

export function renderBadge(count) {
  if (count !== null) validateCount({count})
  const label = count === null ? '—' : new Intl.NumberFormat('en-US').format(count)
  // Use Shields’ 28px geometry and its 10x text coordinate system.
  const units = value => Number(value.toFixed(2))
  const countLength = [...label].reduce((n,char)=>n+(char===','?52.5:char==='-'?50:82.5),0)*19/15
  const rightWidth = Math.max(38,units(24+countLength/10))
  const width = units(leftWidth + rightWidth)
  const description = count === null ? 'Blacklist count unavailable' : 'Blacklist: '+label+' unique accounts'
  return [
    '<svg xmlns="http://www.w3.org/2000/svg" width="'+width+'" height="'+height+'" viewBox="0 0 '+width+' '+height+'" role="img" aria-label="'+description+'">',
    '  <title>'+description+'</title>',
    '  <g shape-rendering="crispEdges">',
    '    <rect width="'+leftWidth+'" height="'+height+'" fill="#afafaf"/>',
    '    <rect x="'+leftWidth+'" width="'+rightWidth+'" height="'+height+'" fill="#454545"/>',
    '  </g>',
    '  <g aria-hidden="true" fill="none" stroke="'+labelColor+'" stroke-width="1.45" stroke-linecap="round">',
    '    <circle cx="19" cy="14" r="6"/>',
    '    <path d="m14.76 9.76 8.48 8.48"/>',
    '  </g>',
    '  <g text-anchor="middle" font-family="Verdana,Geneva,DejaVu Sans,sans-serif" text-rendering="geometricPrecision">',
    '    <text transform="scale(.1)" x="'+units((leftWidth+iconSpan)*5)+'" y="175" fill="'+labelColor+'" font-size="100" textLength="662.5">BLACKLIST</text>',
    '    <text transform="scale(.1)" x="'+units((leftWidth+rightWidth/2)*10)+'" y="185" fill="#fff" font-size="126.67" textLength="'+units(countLength)+'" font-weight="bold">'+label+'</text>',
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
