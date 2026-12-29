(async () => ({
  local: Object.keys(localStorage),
  session: Object.keys(sessionStorage),
  databases: (await indexedDB.databases()).map(d => d.name),
  caches: await caches.keys(),
  registrations: (await navigator.serviceWorker.getRegistrations()).map(r => r.scope)
}))()
