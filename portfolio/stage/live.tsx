import { useState, useRef, type CSSProperties, type PointerEvent } from 'react'
import { createRoot } from 'react-dom/client'
import { Desk } from './desk'
import { Stage } from './kit/stage'
import type { Act } from './kit/act'
import { glide, tap } from './motion'
import { adjust, brightness, initial, largeHome, pin, toggle, type Home } from './home'
import './live.css'

const poster = { ...adjust(initial, 1, 32), selected: 1 }
const rest = { at: 'light-1', x: .62, y: 1.7 }
const shortcut = { at: 'shortcut', x: .16 }

async function slide(a: Act<Home>, from: number, to: number, duration: number) {
  const track = a.rect('brightness')
  const x = (n: number) => track.x + 9 + (track.width - 18) * n / 100
  const y = track.y + track.height / 2
  await glide(a, { x: x(from), y }, 670, to < from ? -.85 : .9)
  await a.drag({ x: x(to), y }, pt => {
    const value = Math.round((pt.x - x(0)) / (x(100) - x(0)) * 100)
    a.put(s => adjust(s, 1, value))
  }, {
    duration,
    path: t => ({ x: x(from + (to - from) * t), y }),
  })
}

async function walkthrough(a: Act<Home>) {
  a.mark('ready')
  await a.wait(720)
  await tap(a, { at: 'light-1', x: .59 }, 490)
  await a.set({ selected: 1 })
  a.mark('bookshelf')
  await a.wait(320)
  await slide(a, 65, 32, 880)
  a.mark('dimmed')
  await a.wait(460)
  await tap(a, 'pin-1', 690, -.65)
  await a.set(s => pin(s, 1))
  a.mark('pinned')
  await a.wait(600)
  await tap(a, shortcut, 820, .8)
  await a.set(s => toggle(s, s.pinned))
  a.mark('bookshelf-off')
  await a.wait(220)
  await glide(a, { at: 'shortcut', x: -.18, y: 1.5 }, 450)
  await a.wait(680)
  await tap(a, shortcut, 480, -.6)
  await a.set(s => toggle(s, s.pinned))
  a.mark('restored')
  await a.wait(480)
  await tap(a, 'pin-0', 740, -.9)
  await a.set(s => pin(s, 0))
  a.mark('repinned')
  await a.wait(440)
  await slide(a, 32, 65, 740)
  await a.wait(240)
  await tap(a, { at: 'light-0', x: .62 }, 620)
  await a.set({ selected: 0 })
  await a.wait(140)
  await glide(a, rest, 540, .68)
  a.mark('home')
  await a.wait(900)
}

function Icon({ pin = false, filled = false, menu = false }) {
  return <svg width="18" height="18" viewBox="0 0 24 24" aria-hidden="true" stroke="currentColor"
    strokeWidth="1.55" strokeLinejoin="round" strokeLinecap="round" fill="none">
    {pin ? <g transform="rotate(42 12 12)">
      <path d="M12 14.2V22"/>
      <path fill={filled ? 'currentColor' : 'none'} d="M8.4 2.4h7.2a1 1 0 0 1 .7 1.7l-1.1 1 .5 5c1.6 1 2.4 2.3 2.5 4H5.8c.1-1.7.9-3 2.5-4l.5-5-1.1-1a1 1 0 0 1 .7-1.7Z"/>
    </g> : menu && filled ? <>
      <path fill="currentColor" d="M9.5 16.2c0-3-2.4-3.6-2.4-6.5a4.9 4.9 0 1 1 9.8 0c0 2.9-2.4 3.5-2.4 6.5Z"/>
      <path d="M10 19h4M11 21.6h2M12 1v1.5M3.1 9.7h1.5M19.4 9.7h1.5M5.5 3.4l1.1 1.1m10.8 0 1.1-1.1"/>
    </> : <>
      <path fill={filled ? '#ffbd44' : 'none'} fillOpacity=".36" d="M9.2 16.2c0-3.6-3.4-4.3-3.4-8a6.2 6.2 0 1 1 12.4 0c0 3.7-3.4 4.4-3.4 8Z"/>
      <path d="M9.7 19h4.6M11 21.6h2"/>
      {filled && <path d="M10 8.8l2 2 2-2M12 10.8v5"/>}
    </>}
  </svg>
}

type SetHome = (s: Home) => void

function Panel({ s, set, pause, large = false }: { s: Home, set: SetHome, pause?: () => void, large?: boolean }) {
  const [query, setQuery] = useState('')
  const [first, setFirst] = useState(1)
  const term = query.trim().toLowerCase()
  const search = (value: string) => {
    if (value.trim().toLowerCase() !== term) setFirst(1)
    setQuery(value)
  }
  const [over, highlight] = useState<number>()
  const drag = useRef<{ x: number, y: number, moved: boolean }>()
  const { selected, pinned, groups, directory: { names } } = s
  const level = brightness(s, selected)
  const count = groups ? s.directory.groups.length : s.levels.length
  const rows = Array.from({ length: count }, (_, i) => groups ? s.levels.length + i : i)
    .filter(i => names[i].toLowerCase().includes(term))
  const range = large ? 'ol-many-dim' : 'ol-dim'
  const tab = (groups: boolean) => {
    if (groups !== s.groups) setFirst(1)
    search('')
    set({ ...s, groups })
  }

  // A pin accepts a click or a drag to another row in this list.
  function destination(e: PointerEvent<HTMLButtonElement>) {
    const row = document.elementFromPoint(e.clientX, e.clientY)?.closest<HTMLElement>('[data-row]')
    if (row && row.closest('.ol-rows') === e.currentTarget.closest('.ol-rows')) return Number(row.dataset.row)
  }

  return <div className="ol-home" onPointerDownCapture={pause} onFocusCapture={pause}
    style={{ '--amount': level + '%', '--light': level / 100 } as CSSProperties}>
    <div className="ol-bar">
      <button data-target="shortcut" disabled={pinned < 0} aria-label={pinned < 0 ? 'No shortcut' : 'Toggle pinned ' + names[pinned]}
        onClick={() => set(toggle(s, pinned))} aria-pressed={pinned >= 0 && !!brightness(s, pinned)}>
        <Icon menu filled={pinned >= 0 && !!brightness(s, pinned)}/>
        <span aria-live="polite">{names[pinned] ?? 'No shortcut'}</span>
      </button>
      <span>9:41</span>
    </div>
    <div className="ol-card">
      <div className="ol-title"><Icon filled={level > 0}/>{names[selected]}</div>
      <div className="ol-range">
        <label htmlFor={range}>
          <svg width="16" height="16" viewBox="0 0 24 24" aria-hidden="true" fill="none" stroke="currentColor" strokeLinecap="round" strokeWidth="1.55">
            <circle cx="12" cy="12" r="4.4"/><path d="M12 2v2m0 16v2M2 12h2m16 0h2M5 5l1.4 1.4m11.2 11.2L19 19M5 19l1.4-1.4M17.6 6.4 19 5"/>
          </svg>Brightness
        </label><span>{level}%</span>
        <input id={range} data-target="brightness" type="range" min="0" max="100" value={level}
          aria-valuetext={level + '%'} onChange={e => set(adjust(s, selected, Number(e.target.value)))}/>
      </div>
      <div className="ol-tabs" data-groups={groups}>
        <button aria-pressed={!groups} onClick={() => tab(false)}>Lights</button>
        <button aria-pressed={groups} onClick={() => tab(true)}>Rooms &amp; zones</button>
      </div>
      {large && <div className="ol-search">
        <svg aria-hidden="true" width="17" height="17" viewBox="0 0 20 20" fill="none" stroke="currentColor" strokeWidth="1.45" strokeLinecap="round">
          <circle cx="8.5" cy="8.5" r="6"/><path d="m13 13 5 5"/>
        </svg>
        <input type="search" value={query} placeholder="Search" aria-label="Search by name"
          onChange={e => search(e.target.value)} onKeyDown={e => { if (e.key === 'Escape') search('') }}/>
        <span role="status">{term ? rows.length + ' / ' : first + '–' + (first + 3) + ' of '}{count}</span>
      </div>}
      <div className="ol-rows" key={Number(groups) + ':' + term} tabIndex={large ? 0 : undefined}
        onScroll={large && !term ? e => {
          const list = e.currentTarget
          const fraction = list.scrollTop / (list.scrollHeight - list.clientHeight)
          setFirst(1 + Math.round(Math.max(0, Math.min(1, fraction)) * (count - 4)))
        } : undefined}
        role="group" aria-label={groups ? 'Rooms and zones' : 'Lights'}>
        {!rows.length && <div className="ol-empty">No matches</div>}
        {rows.map(i =>
          <div className="ol-row" key={i} data-row={i} data-selected={selected === i} data-over={over === i}>
            <button data-target={'light-' + i} aria-pressed={selected === i} onClick={() => set({ ...s, selected: i })}>
              {names[i]}<span>{brightness(s, i) ? brightness(s, i) + '%' : 'Off'}</span>
            </button>
            <button className="ol-pin" data-target={'pin-' + i} aria-label={(pinned === i ? 'Unpin ' : 'Pin ') + names[i]}
              aria-pressed={pinned === i} title={pinned === i ? 'Unpin' : 'Use for menu bar click'}
              onPointerDown={e => {
                if (!e.isPrimary || e.button !== 0) return
                drag.current = { x: e.clientX, y: e.clientY, moved: false }
                e.currentTarget.setPointerCapture(e.pointerId)
              }}
              onPointerMove={e => {
                const start = drag.current
                if (!start || !e.currentTarget.hasPointerCapture(e.pointerId)) return
                if (Math.hypot(e.clientX - start.x, e.clientY - start.y) > 8) start.moved = true
                if (start.moved) highlight(destination(e))
              }}
              onPointerUp={e => {
                if (!drag.current?.moved) return
                const id = destination(e)
                if (id !== undefined && id !== i) set({ ...s, pinned: id })
                highlight(undefined)
              }}
              onPointerCancel={() => { drag.current = undefined; highlight(undefined) }}
              onClick={e => { if (!e.detail || !drag.current?.moved) set(pin(s, i)) }}>
              <Icon pin filled={pinned === i}/>
            </button>
            <button className="ol-toggle" role="switch" aria-checked={!!brightness(s, i)}
              aria-label={names[i]} onClick={() => set(toggle(s, i))}/>
          </div>)}
      </div>
    </div>
  </div>
}

function DirectoryDemo() {
  const [state, set] = useState(largeHome)
  return <Panel s={state} set={set} large/>
}

function Controls({ stopped, manual, set }: { stopped: boolean, manual?: Home, set: SetHome }) {
  return <Stage width={358} height={411} fill initial={initial} poster={poster} play="loop" hold={stopped}
    script={manual ? undefined : walkthrough} cursor={manual ? undefined : { at: rest, ripple: true, style: 'large', idle: false }}
    className="ol-demo" fidelity="realistic">
    {state => <Panel s={manual ?? state} set={set} pause={manual ? undefined : () => set(state)}/>}
  </Stage>
}

function Player({ node }: { node: HTMLElement }) {
  const [stopped, stop] = useState(false)
  const [manual, set] = useState<Home>()
  const desk = node.dataset.scene === 'desk'
  const playing = !stopped && !manual
  const toggle = () => {
    stop(playing)
    if (manual) set(undefined)
  }
  const asset = (file: string) => node.dataset.base + file + (node.dataset.version || '')
  return <>
    {desk ? <Desk asset={asset} stopped={stopped} column={node.hasAttribute('data-column')}/> : <Controls stopped={stopped} manual={manual} set={set}/>}
    <button className="ol-again" type="button" aria-label={playing ? 'Stop animation' : 'Play animation'} onClick={toggle}>
      <svg width="17" height="17" viewBox="0 0 20 20" fill="none" stroke="currentColor" strokeWidth="1.55" strokeLinejoin="round" aria-hidden="true">
        {playing ? <rect x="4" y="4" width="12" height="12" rx="3"/> : <path d="M6 3.8 16.5 10 6 16.2Z"/>}
      </svg>
    </button>
  </>
}

for (const node of document.querySelectorAll<HTMLElement>('[data-scene]')) {
  createRoot(node).render(node.dataset.scene === 'many' ? <DirectoryDemo/> : <Player node={node}/>)
}
