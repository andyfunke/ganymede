(async () => {
  const id = 'GANYMEDE_TOKEN'
  const pane = document.querySelector('#acPane')
  const recent = 'atlas.recent.v1'
  const key = 'atlas.multiverse.2:ganymede-' + id
  const click = label => {
    const button = [...pane.querySelectorAll('button')].find(b => b.textContent.trim() === label && !b.disabled && b.getClientRects().length)
    if (!button) throw Error('Missing ' + label)
    button.click()
  }
  const populated = () => pane.innerText.includes(id + '.py') &&
    /[1-9]\d* worlds · [1-9]\d* bank entries · [1-9]\d* moves/.test(pane.innerText) &&
    !!document.querySelector('#tree [data-key*="dispatch_' + id + '"]')
  document.querySelector('#acMenu').click()
  click('Privacy & data')
  const evidence = {populated:populated(),time:Math.ceil(performance.timeOrigin)}
  if (!evidence.populated) throw Error('No populated session')
  // Distinguish targeted removal from a new profile or blanket storage clear.
  sessionStorage.setItem(recent, '[1]')
  sessionStorage.setItem(key, id)
  sessionStorage.setItem('ganymede.keep', id)
  click('Erase all session data')
  click('Cancel')
  evidence.cancelled = populated() && sessionStorage[key] === id && sessionStorage[recent] === '[1]'
  click('Erase all session data')
  evidence.confirmed = pane.innerText.includes('Erase now')
  return evidence
})()
