import { createRoot } from 'react-dom/client'
import { installVirtualClock } from './kit/clock'
import { Desk } from './desk'

if (location.search.includes('record')) installVirtualClock({ fps: 30 })
createRoot(document.getElementById('root')!).render(<Desk asset={name => '../portfolio/captures/' + name}/>)
