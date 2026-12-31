import type { Act } from './kit/act'
import type { Point, Target } from './kit/measure'

// Stageshow supplies eased progress. Bow out on the way in, pass the
// destination by a few points, then ease back to the exact hit position.
export function glide<S>(a: Act<S>, to: Target, duration: number, bend = 1) {
  return a.move(to, {
    duration,
    path(progress: number, from: Point, end: Point) {
      if (progress === 1) return end
      const dx = end.x - from.x, dy = end.y - from.y
      const distance = Math.hypot(dx, dy)
      const extra = Math.min(.085, 7 / distance)
      const peak = .7
      const settle = Math.max(0, (progress - peak) / (1 - peak))
      const travel = progress < peak
        ? (1 + extra) * (1 - (1 - progress / peak) ** 2)
        : 1 + extra * (1 - settle) ** 2 * (1 + 2 * settle)
      const bow = bend * Math.min(.22, 30 / distance) * Math.sin(Math.PI * travel)
      return { x: from.x + dx * travel - dy * bow, y: from.y + dy * travel + dx * bow }
    },
  })
}

export async function tap<S>(a: Act<S>, to: Target, duration: number, bend = 1) {
  await glide(a, to, duration, bend)
  // The measured target is already hovered, so press without another move.
  await a.click()
}
