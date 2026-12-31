// Render a whole cycle on the Stageshow clock, including every frame of both presses.
// Playwright launches an independent, headless Chromium with a temporary profile.
import { chromium } from 'playwright-core'
import { spawn } from 'node:child_process'
import { once } from 'node:events'
import { writeFile, rename } from 'node:fs/promises'
import { resolve } from 'node:path'
import { pathToFileURL } from 'node:url'

const html = resolve('../../build/scene.html')
await writeFile(html, '<!doctype html><html lang="en"><meta charset="utf-8"><style>body{margin:0;background:#111}</style><title>Office Lamp</title><link rel="stylesheet" href="scene.css"><div id="root"></div><script src="scene.js"></script></html>')
const browser = await chromium.launch({ executablePath: process.env.CHROME_PATH, headless: true })
const url = pathToFileURL(html).href
try {
  for (const [width, height, name] of [[1056, 630, 'desk'], [358, 768, 'portrait']]) {
    const page = await browser.newPage({ viewport: {width, height}, deviceScaleFactor: 2, reducedMotion: 'reduce' })
    page.on('pageerror', error => { throw error })
    await page.goto(url)
    await page.waitForSelector('.ss-stage[data-still]')
    await page.evaluate(() => Promise.all([...document.images].map(i => i.decode())))
    await page.screenshot({ path: '../media/' + name + '.jpg', quality: 96 })
    if (process.argv.includes('--stills')) { await page.close(); continue }
    await page.emulateMedia({ reducedMotion: 'no-preference' })
    await page.goto(url + '?record')
    await page.evaluate(() => Promise.all([...document.images].map(i => i.decode())))
    await page.evaluate(async () => {
      const clock = window.__stageshow.clock
      await clock.settle()
      while (clock.layoutPending) await clock.flushLayout()
    })
    const proc = spawn('ffmpeg', ['-loglevel','error','-y','-f','image2pipe','-framerate','30','-i','pipe:0',
      '-c:v','libx264','-preset','medium','-crf','16','-pix_fmt','yuv420p','-movflags','+faststart',
      '../../build/' + name + '.mp4'], {stdio:['pipe','inherit','inherit']})
    const exit = once(proc, 'exit')
    let previous, first = -1, done = false
    for (let i = 0; i < 400; i++) {
      const mark = await page.evaluate(async () => {
        await window.__stageshow.clock.step()
        return document.querySelector('.ss-stage').dataset.mark
      })
      if (mark !== previous) {
        console.log(name, i, mark)
        if (mark === 'switch-on') {
          if (first < 0) first = i
          else { done = true; break }
        }
        previous = mark
      }
      if (first < 0) continue
      const frame = await page.screenshot({ type: 'jpeg', quality: 97, timeout: 15000 })
      if (!proc.stdin.write(frame)) await once(proc.stdin, 'drain')
    }
    proc.stdin.end()
    const [status] = await exit
    if (status !== 0 || !done) throw Error('Incomplete film')
    await rename('../../build/' + name + '.mp4', '../media/' + name + '.mp4')
    await page.close()
  }
} finally { await browser.close() }
