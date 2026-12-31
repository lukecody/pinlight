const states = {
  unreachable: ['An unreachable lamp with a wall switch hint.', 'Simulated loss of power at the bulb'],
  offline: ['Bridge connection lost with a retry action.', 'Simulated bridge disconnection'],
  setup: ['The app explains how to find the Hue bridge.', 'Pairing  /  Local network discovery']
}
for (const choices of document.querySelectorAll('.choices')) {
  const art = choices.closest('section').querySelector('figure')
  const select = button => {
    const key = button.dataset.shot
    for (const child of choices.children) child.setAttribute('aria-pressed', String(child === button))
    const img = art.querySelector('img')
    img.src = 'captures/' + key + '.png'
    img.alt = states[key][0]
    art.querySelector('figcaption').textContent = states[key][1]
  }
  for (const button of choices.children) button.addEventListener('click', () => select(button))
  window.addEventListener('beforeprint', () => select(choices.firstElementChild))
}
