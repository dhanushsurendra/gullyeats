const path = require('path')
const User = require('../models/User')
const webPush = require('./webPush')

// FIREBASE_SERVICE_ACCOUNT is the service account key: either the JSON itself
// (for hosts that only take env vars) or a path to the downloaded file.
// Without it pushes are skipped, so local runs and tests need no Firebase.
let messaging
function getMessaging() {
  if (messaging !== undefined) return messaging
  const key = process.env.FIREBASE_SERVICE_ACCOUNT
  if (!key) return (messaging = null)
  const { initializeApp, cert } = require('firebase-admin/app')
  const account = key.trim().startsWith('{') ? JSON.parse(key) : require(path.resolve(key))
  initializeApp({ credential: cert(account) })
  return (messaging = require('firebase-admin/messaging').getMessaging())
}

// Ids Firebase says will never work again.
const DEAD = ['messaging/installation-id-not-registered']

/**
 * Pushes [notification] to every phone logged in as a user matching
 * [userFilter]. [channelId] is an Android channel the app creates
 * (MainActivity.kt); [data] reaches the app when the push is tapped.
 * Never throws: a failed push must not fail what triggered it.
 * Resolves to { phones, sent } (both 0 without Firebase).
 */
async function sendToUsers(userFilter, { notification, channelId, data }) {
  let phones = 0
  let sent = 0
  try {
    const fcm = getMessaging()
    const web = !!webPush.publicKey()
    if (!fcm && !web) return { phones, sent }
    const users = await User.find(userFilter).select('+pushIds +webPushSubs').lean()

    const ids = fcm ? users.flatMap((u) => u.pushIds || []) : []
    phones = ids.length
    // Firebase takes at most 500 phones per multicast.
    for (let i = 0; i < ids.length; i += 500) {
      const batch = ids.slice(i, i + 500)
      const result = await fcm.sendEachForMulticast({
        fids: batch,
        notification,
        data,
        // High priority wakes a phone that's dozing.
        android: { priority: 'high', notification: { channelId } },
      })
      sent += result.responses.filter((r) => !r.error).length
      const dead = batch.filter((_, j) => DEAD.includes(result.responses[j].error?.code))
      if (dead.length) await User.updateMany({ pushIds: { $in: dead } }, { $pull: { pushIds: { $in: dead } } })
    }

    if (web) {
      const subs = users.flatMap((u) => u.webPushSubs || [])
      phones += subs.length
      sent += await sendWeb(subs, notification, data)
    }
  } catch (e) {
    console.error('Push failed:', e.message)
  }
  return { phones, sent }
}

/**
 * Web Push to the vendor web app (web/push-sw.js), with the customer pushes'
 * VAPID keys. A fee reminder's tap opens that cart's payment screen
 * (?fee=<cartId>); any other tap just opens the app. Resolves to how many
 * were accepted; subscriptions the browser dropped (404/410) are removed.
 */
async function sendWeb(subs, notification, data) {
  const url = data?.type === 'fee' ? `./?fee=${data.cartId}` : './'
  const payload = JSON.stringify({ ...notification, url })
  const results = await Promise.all(
    subs.map(async (sub) => {
      try {
        await webPush._webpush.sendNotification(sub, payload, { TTL: 60 * 60, urgency: 'high' })
        return 1
      } catch (e) {
        if (e.statusCode === 404 || e.statusCode === 410) {
          await User.updateMany({ 'webPushSubs.endpoint': sub.endpoint }, { $pull: { webPushSubs: { endpoint: sub.endpoint } } })
        } else console.error('Web push failed:', e.statusCode || e.message)
        return 0
      }
    }),
  )
  return results.reduce((a, b) => a + b, 0)
}

// shortcut: pushes are English only (the server doesn't know each phone's language); send per-language text if vendors ask.

/**
 * Pushes a new QR order to the cart's owner and staff, so phones with the
 * app in the background or closed still hear it (the socket only reaches an
 * open app).
 */
function notifyNewOrder(cart, order) {
  const items = order.orderItems.map((i) => `${i.quantity}× ${i.name}`).join(', ')
  return sendToUsers(
    { $or: [{ _id: cart.userId }, { role: 'staff', cartId: cart._id }] },
    {
      notification: {
        title: `New order #${order.orderNumber} · ${cart.cartName}`,
        body: `₹${order.totalPrice} · ${items}`,
      },
      // v2: plays as a notification, so silent / vibrate mode applies (the
      // old channel rang as an alarm). Older app builds lack it and show
      // the push on Android's default channel with the default sound.
      channelId: 'new_orders_v2',
    },
  )
}

/**
 * Saves a phone's Firebase Installation ID for [userId]. A phone belongs to
 * one login at a time.
 */
async function savePushId(userId, id) {
  await User.updateMany({ pushIds: id }, { $pull: { pushIds: id } })
  // Keep the newest 10, so phones that were reset without logging out age out.
  await User.updateOne({ _id: userId }, { $push: { pushIds: { $each: [id], $slice: -10 } } })
}

/** Saves a browser's push subscription for [userId]; a browser belongs to one login at a time. */
async function saveWebPush(userId, sub) {
  await User.updateMany({ 'webPushSubs.endpoint': sub.endpoint }, { $pull: { webPushSubs: { endpoint: sub.endpoint } } })
  await User.updateOne({ _id: userId }, { $push: { webPushSubs: { $each: [sub], $slice: -10 } } })
}

module.exports = { notifyNewOrder, sendToUsers, savePushId, saveWebPush, _setMessaging: (m) => (messaging = m) }
