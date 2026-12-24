import { writeFileSync } from 'node:fs'
import { pathToFileURL } from 'node:url'

const [playwright, address = 'http://127.0.0.1:8787/', executablePath] = process.argv.slice(2)
if (!playwright) throw new Error('node site/stills.mjs PATH-TO-PLAYWRIGHT-CORE/index.mjs [ADDRESS] [BROWSER]')
const { chromium } = await import(pathToFileURL(playwright))
const save = (name, bytes) => writeFileSync(new URL(name, import.meta.url), bytes)
const browser = await chromium.launch({ executablePath })
const open = async (width, height, colorScheme, scale, path = '?at=1e9') => {
  const page = await browser.newPage({ viewport: { width, height }, deviceScaleFactor: scale, colorScheme, bypassCSP: true })
  await page.goto(new URL(path, address).href)
  return page
}

for (const [shape, width, height] of [['', 1440, 900], ['-phone', 320, 568]]) {
  for (const [scheme, name] of [['light', 'day'], ['dark', 'night']]) {
    const page = await open(width, height, scheme, 2)
    await page.waitForFunction(() => window.bgit)
    const picture = await page.evaluate(() => { window.bgit.seek(1e9); return document.querySelector('canvas').toDataURL('image/webp', 0.92) })
    save(`line${shape}-${name}.webp`, Buffer.from(picture.split(',')[1], 'base64'))
  }
}

const card = await open(1200, 630, 'dark', 1)
await card.waitForFunction(() => window.bgit)
await card.addStyleTag({ content: `
  .first { height: 630px; min-height: 0; }
  header { height: 96px; padding: 0 72px; font-size: 24px; }
  header nav, .say p, .lane.git, .who, .time, .under, wlkr-footer, .part { display: none !important; }
  .name { gap: 14px; } .name img { width: 40px; height: 40px; }
  .say { padding: 24px 72px 0; } h1 { font-size: 104px; }
  .race { padding: 0; } .bgit { height: 335px; max-height: none; padding: 0; }
` })
await card.evaluate(() => document.fonts.ready)
await card.waitForTimeout(300)
save('card.png', await card.screenshot())

const icon = await open(180, 180, 'dark', 1, 'favicon.svg')
await icon.evaluate(() => { document.querySelector('clipPath rect').setAttribute('rx', 0) })
save('apple-touch-icon.png', await icon.screenshot())
await browser.close()
