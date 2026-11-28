// Vendor order alerts on the web (backend utils/push.js sendToUsers): shows
// the push; a tap opens or focuses the app. A fee reminder's URL carries
// ?fee=<cartId>, which opens that cart's payment screen. Nothing is cached.
self.addEventListener('install', () => self.skipWaiting())
self.addEventListener('activate', (event) => event.waitUntil(self.clients.claim()))

self.addEventListener('push', (event) => {
  const { title = 'GullyEats', body = '', tag, url = './' } = event.data ? event.data.json() : {}
  event.waitUntil(
    self.registration.showNotification(title, {
      body,
      tag,
      icon: 'icons/Icon-192.png',
      badge: 'icons/Icon-192.png',
      data: { url },
      vibrate: [400, 200, 400],
    }),
  )
})

self.addEventListener('notificationclick', (event) => {
  event.notification.close()
  const url = new URL(event.notification.data?.url || './', self.registration.scope).href
  const plain = url === self.registration.scope
  event.waitUntil(
    self.clients.matchAll({ type: 'window', includeUncontrolled: true }).then((tabs) => {
      const tab = tabs.find((t) => t.url.startsWith(self.registration.scope))
      if (!tab) return self.clients.openWindow(url)
      // Only a fee reminder needs the app reloaded on its page.
      return tab.focus().then((t) => (plain ? t : (t || tab).navigate(url))).catch(() => self.clients.openWindow(url))
    }),
  )
})
