import {checkControls, checkAutoplay, checkDirectory} from './check-motion.mjs'
import { chromium } from 'playwright-core'
import { resolve } from 'node:path'
import { pathToFileURL } from 'node:url'
import { mkdir } from 'node:fs/promises'
import assert from 'node:assert/strict'

const browser = await chromium.launch({ executablePath:process.env.CHROME_PATH, headless:true })
try {
  await mkdir('../../output/pdf',{recursive:true})
  await mkdir('../../build',{recursive:true})
  const url = pathToFileURL(resolve('../index.html')).href
  for (const width of [1440, 390, 320, 760, 820]) {
    const page = await browser.newPage({viewport:{width,height:900}, reducedMotion:'reduce', hasTouch:width < 450})
    const errors = []
    page.on('pageerror', e => errors.push(e.message))
    page.on('requestfailed', request => {
      errors.push(request.url())
    })
    await page.goto(url)
    await page.evaluate(() => Promise.all(Array.from(document.images, i=>i.decode())))
    assert.equal(await page.evaluate(() => document.documentElement.scrollWidth),width)
    await checkControls(page,width)
    if (width === 1440 || width === 390) {
      await page.screenshot({path:'../../build/page-'+width+'.png',fullPage:true})
      if (width === 1440) await page.pdf({path:'../../output/pdf/Office-Lamp.pdf',printBackground:true,preferCSSPageSize:true})
      for (const button of await page.locator('[data-shot]').all()) {
        if (width < 450) await button.tap()
        else await button.click()
        const chosen = await button.evaluate(async el => {
          const img = el.closest('section').querySelector('img')
          await img.decode()
          return img.src.endsWith('/' + el.dataset.shot + '.png') && el.ariaPressed === 'true'
        })
        assert(chosen)
      }
    }
    await checkDirectory(page,width)
    if(width === 1440 || width === 390) await checkAutoplay(page)
    assert.deepEqual(errors,[])
    console.log(width,'passed')
    await page.close()
  }
} finally { await browser.close() }
