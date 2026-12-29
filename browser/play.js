(async () => {
  const id = 'GANYMEDE_TOKEN'
  const offline = GANYMEDE_OFFLINE
  const find = selector => document.querySelector(selector)
  const text = selector => find(selector)?.textContent || ''
  async function until(test, name, seconds = 15) {
    const end = Date.now() + seconds * 1000
    do {
      const result = test()
      if (result) return result
      await new Promise(ok => setTimeout(ok, 75))
    } while (Date.now() < end)
    throw Error('Missing ' + name)
  }
  async function click(label, parent = document) {
    const target = await until(() => [...parent.querySelectorAll('button')].find(
      b => b.textContent.trim() === label && b.getClientRects().length && !b.disabled), label)
    target.click()
  }
  function select(label, value) {
    const el = find('.wheelTurns select[aria-label="' + label + '"]')
    el.value = value
    if (el.value !== value) throw Error('Missing option ' + value)
    el.dispatchEvent(new Event('change'))
  }
  async function cast(op) {
    select('Patron operation', op)
    await click('Cast move', find('.wheelTurns'))
    await until(() => text('.turnResult strong').startsWith(op) &&
      text('.turnResult strong').includes('ran locally'), op)
    return JSON.parse(text('.turnResult pre'))
  }

  // This Python is data. The first line would signal execution in browser Python.
  const name = 'dispatch_' + id
  const source = [
    "from js import document",
    "document.documentElement.dataset.ganymede = '" + id + "'",
    "def parse(x):",
    "    return x",
    "def " + name + "(x):",
    "    return parse(x) + parse(x)",
    ""
  ].join('\n')
  const transfer = new DataTransfer()
  transfer.items.add(new File([source], id + '.py'))
  document.dispatchEvent(new DragEvent('drop', {dataTransfer:transfer,bubbles:true,cancelable:true}))
  const knot = await until(() => [...document.querySelectorAll('#tree [data-key*="'+name+'"]')].pop(), name)
  knot.dispatchEvent(new KeyboardEvent('keydown', {key:'Enter',bubbles:true}))
  await click('Janus')
  const packet = find('[aria-label="Janus inputs"]')
  const bound = packet.value.includes(name)
  await click('Cast')
  await until(() => /Probe · shared|could not run/.test(text('#programResult')), 'Janus probe', 93)
  const probe = /Probe · shared/.test(text('#programResult')) && /in browser/i.test(text('#programResult'))
  const evidence = {name, bound, probe}
  if (offline) {
    await click('Play Patrons')
    select('Patron','archimedes')
    const decoder = await cast('archimedes.decoder')
    evidence.decoder = decoder.kind === 'decoder' && decoder.classes.some(c => c.ids.length >= 2) ||
                       decoder.kind === 'blind_pair' && decoder.pair.length === 2
    select('Patron','codegen')
    const code = await cast('codegen.py_apart')
    evidence.code = code.reconstructed.includes(name) && code.reconstructed.includes('parse(x) + parse(x)')
    select('Carry output','reconstructed')
    await click('Carry result')
    select('Patron','testgen')
    await click('Use result → source')
    const actual = JSON.parse(find('[aria-label="Move inputs"]').value)
    const tests = await cast('testgen.pieces')
    evidence.mutations = actual.source === code.reconstructed &&
      tests.mutations.some(m => m[2].includes(name) && m[2].trim() !== actual.source.trim())
    await click('Harmony')
    const panel = find('#hmPanel')
    await click('Orbit 48', panel)
    await click('Play', panel)
    await click('Create', panel)
    await click('Commit to Bank', panel)
    evidence.bank = /Banked/.test(text('#hmPanel'))
    evidence.eraseOffered = [...document.querySelectorAll('button')].some(b => /erase all session data/i.test(b.textContent))
  }
  evidence.inert = document.documentElement.dataset.ganymede !== id
  return evidence
})()
