const { test, afterEach } = require('node:test')
const assert = require('node:assert')
const { stub, restoreAll, q } = require('./helpers')
const User = require('../models/User')
const push = require('../utils/push')

afterEach(() => { restoreAll(); push._setMessaging(undefined) })

const cart = { _id: 'c1', userId: 'u1', cartName: 'Raju Chaats' }
const order = { orderNumber: 12, totalPrice: 90, orderItems: [{ quantity: 2, name: 'Pani Puri' }] }

test('pushes a new order to owner and staff and drops dead ids', async () => {
  let filter, sent, pulled
  stub(User, 'find', (f) => { filter = f; return q([{ pushIds: ['a', 'b'] }, { pushIds: ['c'] }]) })
  stub(User, 'updateMany', async (f, u) => { pulled = { f, u } })
  push._setMessaging({
    sendEachForMulticast: async (m) => {
      sent = m
      return { responses: [{}, { error: { code: 'messaging/installation-id-not-registered' } }, { error: { code: 'messaging/internal-error' } }] }
    },
  })

  await push.notifyNewOrder(cart, order)

  assert.deepStrictEqual(filter.$or, [{ _id: 'u1' }, { role: 'staff', cartId: 'c1' }])
  assert.deepStrictEqual(sent.fids, ['a', 'b', 'c'])
  assert.strictEqual(sent.notification.title, 'New order #12 · Raju Chaats')
  assert.strictEqual(sent.notification.body, '₹90 · 2× Pani Puri')
  assert.strictEqual(sent.android.notification.channelId, 'new_orders_v2')
  assert.deepStrictEqual(pulled.f, { pushIds: { $in: ['b'] } })
})

test('a failed push never throws, and no Firebase key means no push', async () => {
  stub(User, 'find', () => { throw new Error('db down') })
  push._setMessaging({ sendEachForMulticast: async () => assert.fail() })
  await push.notifyNewOrder(cart, order)

  push._setMessaging(null)
  await push.notifyNewOrder(cart, order)
})

// ---- vendor web app (iPhone): Web Push alongside Firebase ----
const webPush = require('../utils/webPush')
const vendorController = require('../controllers/vendorController')
const { call } = require('./helpers')

const KEYS = webPush._webpush.generateVAPIDKeys()
const sub = (n) => ({ endpoint: `https://web.push.apple.com/${n}`, keys: { p256dh: 'p'.repeat(87), auth: 'a'.repeat(22) } })
function withKeys() {
  process.env.WEBPUSH_PUBLIC_KEY = KEYS.publicKey
  process.env.WEBPUSH_PRIVATE_KEY = KEYS.privateKey
  webPush._reset()
}
afterEach(() => {
  delete process.env.WEBPUSH_PUBLIC_KEY
  delete process.env.WEBPUSH_PRIVATE_KEY
  webPush._reset()
})

test('web vendors get the push too, a fee tap opens its cart, and dropped subscriptions are removed', async () => {
  withKeys()
  push._setMessaging(null) // web only, without Firebase
  const sent = []
  let pulled
  stub(User, 'find', (f) => q([{ webPushSubs: [sub(1), sub(2)] }, { pushIds: ['x'] }]))
  stub(User, 'updateMany', async (f, u) => { pulled = { f, u } })
  stub(webPush._webpush, 'sendNotification', async (s, payload) => {
    if (s.endpoint.endsWith('/2')) throw Object.assign(new Error('gone'), { statusCode: 410 })
    sent.push({ s, payload: JSON.parse(payload) })
  })

  const result = await push.sendToUsers({}, { notification: { title: 'Fee due', body: '₹4' }, channelId: 'fees', data: { type: 'fee', cartId: 'c9' } })

  assert.deepStrictEqual(result, { phones: 2, sent: 1 })
  assert.deepStrictEqual(sent[0].s, sub(1))
  assert.deepStrictEqual(sent[0].payload, { title: 'Fee due', body: '₹4', url: './?fee=c9' })
  assert.deepStrictEqual(pulled, { f: { 'webPushSubs.endpoint': sub(2).endpoint }, u: { $pull: { webPushSubs: { endpoint: sub(2).endpoint } } } })

  sent.length = 0
  await push.notifyNewOrder(cart, order)
  assert.strictEqual(sent[0].payload.url, './')
  assert.strictEqual(sent[0].payload.title, 'New order #12 · Raju Chaats')
})

test('saving a web subscription moves it to this login and refuses junk', async () => {
  const calls = []
  stub(User, 'updateMany', async (f, u) => calls.push(['many', f, u]))
  stub(User, 'updateOne', async (f, u) => calls.push(['one', f, u]))

  const bad = await call(vendorController.saveWebPush, { user: { _id: 'u1' }, body: { subscription: { endpoint: 'http://evil' } } })
  assert.strictEqual(bad.status, 400)
  assert.strictEqual(calls.length, 0)

  const ok = await call(vendorController.saveWebPush, { user: { _id: 'u1' }, body: { subscription: sub(3) } })
  assert.strictEqual(ok.status, 200)
  assert.deepStrictEqual(calls[0], ['many', { 'webPushSubs.endpoint': sub(3).endpoint }, { $pull: { webPushSubs: { endpoint: sub(3).endpoint } } }])
  assert.deepStrictEqual(calls[1], ['one', { _id: 'u1' }, { $push: { webPushSubs: { $each: [sub(3)], $slice: -10 } } }])
})
