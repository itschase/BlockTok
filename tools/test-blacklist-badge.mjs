import test from 'node:test'
import assert from 'node:assert/strict'
import { mkdtemp, readFile, rm, stat, utimes, writeFile } from 'node:fs/promises'
import { tmpdir } from 'node:os'
import { join } from 'node:path'
import { countSource, renderBadge, syncBlacklistBadge, validateCount } from './sync-blacklist-badge.mjs'

test('badge is 28px tall, uses the matching font family and a count two points larger, and grows with the number',()=>{
  const initial=renderBadge(null)
  const small=renderBadge(12)
  const large=renderBadge(1234567)
  assert.match(initial,/Blacklist count unavailable/)
  assert.match(small,/height="28"/)
  assert.match(small,/font-family="Verdana,Geneva,DejaVu Sans,sans-serif"/)
  assert.match(small,/y="175"[^>]*font-size="100"[^>]*>BLACKLIST</)
  assert.match(small,/y="185"[^>]*font-size="126\.67"[^>]*font-weight="bold">12</)
  assert.match(small,/aria-hidden="true" fill="none" stroke="#242424"/)
  assert.match(small,/<circle cx="19" cy="14" r="6"\/>/)
  assert.match(small,/text-rendering="geometricPrecision"/)
  assert.match(large,/>1,234,567</)
  const span = svg => Number(svg.match(/width="([\d.]+)"/)[1])
  assert.ok(span(large)>span(small))
  for(const svg of [small,large]){
    const centers=[...svg.matchAll(/transform="scale\(\.1\)" x="([\d.]+)"/g)].map(m=>Number(m[1])/10)
    assert.ok(Math.abs(centers[0]-(110.25+20)/2)<0.002)
    assert.ok(Math.abs(centers[1]-(110.25+span(svg))/2)<0.002)
  }
})

test('snapshot parser accepts zero but does not coerce blanks, strings, large or fractional values',()=>{
  assert.equal(validateCount({count:0}),0)
  for(const count of [null,undefined,-1,'2',2.1,Infinity,Number.MAX_SAFE_INTEGER+1]) {
    assert.throws(()=>validateCount({count}),/nonnegative safe-integer/)
  }
})

test('sync writes only the count, creates matching static SVG, and skips all writes when unchanged',async()=>{
  const dir=await mkdtemp(join(tmpdir(),'blocktok-count-fixture-'))
  try {
    const jsonFile=join(dir,'blacklist-count.json'),svgFile=join(dir,'blacklist-count.svg')
    await writeFile(jsonFile,'{"count":null}\n')
    await writeFile(svgFile,renderBadge(null))
    let body={count:1276,ignore:'not copied to public assets'}
    let code=200
    const fetcher=async(url,init)=>{
      assert.equal(url,countSource)
      assert.equal(init.redirect,'error')
      assert.equal(init.headers.accept,'application/json')
      return new Response(JSON.stringify(body),{status:code})
    }
    const sync=()=>syncBlacklistBadge({fetcher,jsonFile,svgFile})
    assert.deepEqual(await sync(),{count:1276,changed:true})
    assert.deepEqual(JSON.parse(await readFile(jsonFile,'utf8')),{count:1276})
    assert.equal(await readFile(svgFile,'utf8'),renderBadge(1276))
    const old=new Date(2000,1,1)
    await utimes(jsonFile,old,old)
    await utimes(svgFile,old,old)
    assert.deepEqual(await sync(),{count:1276,changed:false})
    assert.equal((await stat(jsonFile)).mtimeMs,old.getTime())
    assert.equal((await stat(svgFile)).mtimeMs,old.getTime())
    body={count:null}
    await assert.rejects(sync,/nonnegative safe-integer/)
    code=503
    await assert.rejects(sync,/HTTP 503/)
    assert.equal((await stat(jsonFile)).mtimeMs,old.getTime())
    assert.equal((await stat(svgFile)).mtimeMs,old.getTime())
    body={count:0}
    code=200
    assert.deepEqual(await sync(),{count:0,changed:true})
    assert.equal(await readFile(svgFile,'utf8'),renderBadge(0))
  } finally {
    await rm(dir,{recursive:true,force:true})
  }
})
