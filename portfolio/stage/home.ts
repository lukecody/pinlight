// Both the animated example and the large household use these same actions.
export type Home = {
  directory: Directory
  selected: number
  pinned: number
  groups: boolean
  levels: number[]
  memory: number[]
}
export type Directory = { names: string[], groups: number[][] }

export const studio: Directory = {
  names: ['Desk lamp', 'Bookshelf', 'Ceiling', 'Studio'],
  groups: [[0, 1, 2]],
}

const largeGroups = Array.from({ length: 20 }, (_, group) =>
  Array.from({ length: 6 }, (_, offset) => group * 6 + offset))
export const household: Directory = {
  names: [
    ...Array.from({ length: 120 }, (_, i) => 'Light ' + (i + 1)),
    ...largeGroups.map((_, i) => (i < 10 ? 'Room ' : 'Zone ') + (i + 1)),
  ],
  groups: largeGroups,
}

export function home(directory: Directory, levels: number[]): Home {
  return { directory, selected: 0, pinned: 0, groups: false, levels, memory: levels.map(v => v || 80) }
}

export const initial = home(studio, [72, 65, 0])
export const largeHome = home(household, Array.from({ length: 120 }, (_, i) => [72, 35, 0, 48, 85, 0][i % 6]))

function members(s: Home, id: number) {
  return s.directory.groups[id - s.levels.length] ?? [id]
}

export function brightness(s: Home, id: number) {
  return Math.max(...members(s, id).map(i => s.levels[i]))
}

export function adjust(s: Home, id: number, level: number): Home {
  const levels = s.levels.slice()
  const memory = s.memory.slice()
  for (const i of members(s, id)) {
    levels[i] = level
    if (level) memory[i] = level
  }
  return { ...s, levels, memory }
}

export function toggle(s: Home, id: number) {
  const restore = Math.max(...members(s, id).map(i => s.memory[i]))
  return adjust(s, id, brightness(s, id) ? 0 : restore)
}

export function pin(s: Home, id: number) {
  return { ...s, pinned: s.pinned === id ? -1 : id }
}
