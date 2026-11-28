const { test, afterEach } = require('node:test')
const assert = require('node:assert')
const { appVersion } = require('../controllers/vendorController')

const call = () => {
  let body
  appVersion({}, { json: (b) => (body = b) })
  return body.data
}
afterEach(() => {
  delete process.env.VENDOR_APP_MIN_BUILD
  delete process.env.VENDOR_APP_STORE_URL
})

test('no minimum set: every build is allowed, and the Play listing is the store', () => {
  assert.deepStrictEqual(call(), { minBuild: 0, storeUrl: 'https://play.google.com/store/apps/details?id=com.gullyeats.vendor' })
})

test('the host sets the minimum build and store link; junk counts as none', () => {
  process.env.VENDOR_APP_MIN_BUILD = '7'
  process.env.VENDOR_APP_STORE_URL = 'https://gullyeats.in/app'
  assert.deepStrictEqual(call(), { minBuild: 7, storeUrl: 'https://gullyeats.in/app' })
  process.env.VENDOR_APP_MIN_BUILD = 'abc'
  assert.strictEqual(call().minBuild, 0)
})
