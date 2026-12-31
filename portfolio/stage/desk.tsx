import { Stage } from './kit/stage'
import type { Act } from './kit/act'
import { glide, tap } from './motion'
import './scene.css'

// Adapted from Benji Taylor's Stageshow close-up. The UI comes from Office Lamp's
// native capture command, so even the smallest labels track the shipping view.
type Scene = { on: boolean }
const initial = { on: false }
const poster = { on: true }
const rest = { at: 'power', x: -2.1, y: -1.6 }
const clear = { at: 'power', x: -1.35, y: -1.6 }

async function script(a: Act<Scene>) {
  a.mark('ready')
  await a.wait(720)
  a.mark('switch-on')
  await tap(a, 'power', 620, -.85)
  a.put(poster)
  await a.wait(160)
  await glide(a, clear, 710, .85)
  a.mark('lit')
  await a.wait(3300)
  a.mark('switch-off')
  await tap(a, 'power', 640, .85)
  a.put(initial)
  await a.wait(180)
  await glide(a, rest, 670, -.85)
  a.mark('dusk')
  await a.wait(900)
}

export function Desk({ asset, stopped = false, column = false }: { asset: (file: string) => string, stopped?: boolean, column?: boolean }) {
  return <Stage width={column ? 640 : 1056} height={column ? 552 : 630} compact={{ below: column ? 500 : 590, width: 358, height: 768 }}
    initial={initial} poster={poster} script={script} hold={stopped} play="loop" fill fidelity="realistic"
    cursor={{ at: rest, style: 'large', ripple: true, idle: false }} className={column ? 'desk ol-column' : 'desk'}>
    {(s) => <>
      <div className="ol-set">
        <div className="ol-room ol-lit" data-lit={s.on}/>
        <div className="ol-surface"/>
        <div className="ol-fixture">
          <img alt="" src={asset("lamp-off.webp")}/>
          <img alt="" className="ol-lit" data-lit={s.on} src={asset("lamp-lit.webp")}/>
        </div>
      </div>
      <div className="ol-panel" data-crop="">
        <img alt="" className="ol-lit" data-lit={!s.on} src={asset("off.png")}/>
        <img alt="" className="ol-lit" data-lit={s.on} src={asset("evening.png")}/>
        <span data-target="power" data-cursor="pointer"/>
      </div>
    </>}
  </Stage>
}
