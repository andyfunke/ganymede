(() => {
  const erase = [...document.querySelectorAll('#acPane[open] button')].find(b =>
    b.textContent === 'Erase now' && !b.disabled && b.getClientRects().length)
  if (!erase) throw Error('Confirmation unavailable')
  // Return before the click destroys this document. The observer waits for load.
  setTimeout(() => erase.click(), 75)
  return true
})()
