(async () => {
  const id = 'GANYMEDE_TOKEN'
  await new Promise(ok => setTimeout(ok, 450))
  const pane = document.querySelector('#acPane')
  document.querySelector('#acMenu').click()
  const data = [...pane.querySelectorAll('button')].find(b => b.textContent === 'Privacy & data')
  data.click()
  const values = [...document.querySelectorAll('input,textarea')].map(e => e.value)
  const text = [document.body.textContent,...values,...Object.values(sessionStorage)].join('\n')
  return {
    fresh: performance.timeOrigin > GANYMEDE_START && location.href === 'https://atlas.staticdomains.app/',
    empty: pane.innerText.includes('No program · 0 worlds · 0 bank entries · 0 moves') &&
      !document.querySelector('.wheelTurns, #programView, #hmOverlay'),
    scoped: sessionStorage['ganymede.keep'] === id && sessionStorage.getItem('atlas.recent.v1') === null &&
      sessionStorage.getItem('atlas.multiverse.2:ganymede-' + id) === null,
    clean: !document.body.outerHTML.includes(id) && !document.body.outerHTML.includes('GANYMEDE_ONLINE') &&
      !text.includes('GANYMEDE_ONLINE') && Object.keys(sessionStorage).filter(k => k !== 'ganymede.keep')
        .every(k => !sessionStorage[k].includes(id)) && values.every(v => !v.includes(id))
  }
})()
