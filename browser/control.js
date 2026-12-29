(async () => {
  // This origin is fulfilled locally before any real site is opened.
  const secret = 'GANYMEDE_TOKEN'
  localStorage.setItem('transient', secret)
  localStorage.removeItem('transient')
  localStorage.setItem('retained', secret)
  sessionStorage.setItem('trial', secret)
  document.cookie = 'witness=' + secret + '; Secure; SameSite=Strict'
  document.documentElement.dataset.ganymede = secret
  await new Promise((ok, fail) => {
    const request = indexedDB.open('trial')
    request.onerror = fail
    request.onsuccess = () => { request.result.close(); ok() }
  })
  await fetch('/post?' + secret, {method:'POST',body:secret})
  // Loopback only. Observe creation, never send an application message.
  function channels(scope, token) {
    const path = '127.0.0.1:1/' + scope + '-' + token
    const socket = new WebSocket('wss://' + path)
    const transport = new WebTransport('https://' + path)
    transport.ready.catch(() => {})
    transport.closed.catch(() => {})
    setTimeout(() => { socket.close(); transport.close() }, 150)
  }
  channels('page',secret)
  const code = '(' + channels + ")('worker','GANYMEDE_TOKEN');fetch('data:text/plain,worker-GANYMEDE_TOKEN').then(()=>postMessage('done'))"
  const worker = new Worker(URL.createObjectURL(new Blob([code], {type:'text/javascript'})))
  await new Promise((ok, fail) => {worker.onmessage = ok; worker.onerror = fail})
  await new Promise(ok => setTimeout(ok, 400))
  worker.terminate()
  return {
    signal: document.documentElement.dataset.ganymede,
    cookie: document.cookie, retained: localStorage.retained,
    database: (await indexedDB.databases()).some(x => x.name === 'trial')
  }
})()
