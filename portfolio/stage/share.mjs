// Run after npm run build. Keep the warm poster and film in the same composition.
import { chromium } from 'playwright-core'
import { writeFile, mkdir } from 'node:fs/promises'
import { execFileSync } from 'node:child_process'
import { resolve } from 'node:path'
import { pathToFileURL } from 'node:url'

const html = resolve('../../build/share.html')
const frames = resolve('../../build/share-frames')
await mkdir(frames, {recursive:true})
await writeFile(html, `<!doctype html><html lang="en"><meta charset="utf-8">
<title>Pinlight · Philips Hue for Mac</title><link rel="stylesheet" href="scene.css">
<style>
body{background:#1c1612;color:#fff8ed;margin:0;font-family:-apple-system,BlinkMacSystemFont,sans-serif;overflow:hidden}
#root{position:absolute;left:311px;width:1073px;top:0;mask-image:linear-gradient(90deg,transparent,#000 31%)}
.desk .ol-panel{right:170px}
header{position:absolute;left:75px;top:170px}
img.logo{width:86px;margin:0 0 8px -8px}
h1{font-size:102px;letter-spacing:-.05em;line-height:1.04;font-weight:610;margin:0}
p{font-size:39px;font-weight:460;letter-spacing:-.026em;margin:21px 0 0;color:#ffdfb3;line-height:1.15}
</style>
<div id="root"></div>
<header><img class="logo" alt="" src="../docs/icon.png"><h1>Pinlight</h1><p>Philips Hue in your<br>Mac menu bar.</p></header>
<script src="scene.js"></script></html>`)
const browser = await chromium.launch({executablePath:process.env.CHROME_PATH,headless:true})
try {
  const page = await browser.newPage({viewport:{width:1280,height:640}, reducedMotion:'reduce'})
  const url = pathToFileURL(html).href
  const decode = () => page.evaluate(() => Promise.all([...document.images].map(i=>i.decode())))
  await page.goto(url)
  await page.waitForSelector('.ss-stage[data-still]')
  await decode()
  await page.screenshot({path:'../../docs/pinlight.png'})
  if (!process.argv.includes('--still')) {
    await page.emulateMedia({reducedMotion:'no-preference'})
    await page.goto(url+'?record')
    await decode()
    await page.evaluate(async()=>{
      const c=window.__stageshow.clock
      await c.settle()
      while(c.layoutPending) await c.flushLayout()
    })
    let last, count=0, done=false
    for(let i=0;i<450;i++) {
      const mark=await page.evaluate(async()=>{
        await window.__stageshow.clock.step()
        return document.querySelector('.ss-stage').dataset.mark
      })
      if(mark!==last) {
        console.log(i,mark)
        if(mark==='switch-on' && count) {done=true;break}
        last=mark
      }
      if(!count && mark!=='switch-on') continue
      await page.screenshot({type:'jpeg',quality:97,path:frames+'/'+(count++)+'.jpg'})
    }
    if(!done) throw Error('Incomplete loop')
    execFileSync('ffmpeg',['-y','-loglevel','error','-framerate',count+'/10','-i',frames+'/%d.jpg',
      '-vf','fps=30','-frames:v','300','-c:v','libx264','-crf','16','-pix_fmt','yuv420p',
      '-movflags','+faststart','../../docs/pinlight.mp4'])
  }
} finally {await browser.close()}
