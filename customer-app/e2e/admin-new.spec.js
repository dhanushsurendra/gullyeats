// ADM-064..068: the admin pages added for launch: Send message, Area alerts, live
// notifications (toast, bell, page), sidebar to-do badges and Platform Health.
// Send message only ever targets this file's throwaway cart, whose one "phone" is a
// made-up Firebase ID, so nothing reaches a real phone.
import { test, expect } from '@playwright/test'
import { adminLogin, call, onboardVendor, secrets } from './helpers.js'
import { ADMIN } from './urls.js'

test.use({ baseURL: ADMIN, viewport: { width: 1280, height: 800 }, isMobile: false, hasTouch: false })

let admin
test.beforeAll(async () => {
  admin = await adminLogin()
})
async function signIn(page) {
  const { adminEmail, adminPassword } = secrets()
  await page.goto('/login')
  await page.locator('input[type=email]').fill(adminEmail)
  await page.locator('input[type=password]').fill(adminPassword)
  await page.getByRole('button', { name: 'Sign in' }).click()
  await expect(page).not.toHaveURL(/\/login/)
}
// The bell's label carries the unread count ("Notifications, 4 unread").
const bell = (page) => page.locator('header').getByRole('button', { name: /^Notifications/ })
const unread = async (page) => Number((await bell(page).getAttribute('aria-label')).match(/(\d+) unread/)?.[1] || 0)

test('ADM-064 Send message: pick one cart by search, see its reach, send, and it is in the Action log', async ({ page }) => {
  const v = await onboardVendor({ cartName: `QA-Msg ${Date.now() % 1e5}` })
  // A made-up Firebase Installation ID: Firebase refuses it, so the send reaches no phone.
  expect((await call('POST', '/vendors/push-id', { token: v.token, body: { id: `qa-e2e-not-a-phone-${Date.now()}` } })).status).toBe(200)
  await signIn(page)
  await page.goto('/broadcast')
  await page.getByRole('button', { name: 'Pick carts', exact: true }).click()
  await expect(page.getByText('Add carts above.')).toBeVisible()
  await page.getByRole('combobox', { name: 'Add a cart' }).fill(v.cartName)
  await page.getByRole('option').filter({ hasText: v.cartName }).click()
  await expect(page.getByRole('button', { name: `Remove ${v.cartName}` })).toBeVisible()
  await expect(page.getByText('1 cart · 1 person · 1 on the app · 1 phone')).toBeVisible()

  const send = page.getByRole('button', { name: `Send to ${v.cartName}` })
  await expect(send).toBeDisabled()
  await page.getByPlaceholder('e.g. Platform fee due').fill('QA test message')
  await page.getByPlaceholder('What vendors should know').fill('Sent by the e2e tests to a test cart.')
  await expect(page.getByLabel('Preview').getByText('QA test message')).toBeVisible()
  await send.click()
  const dialog = page.getByRole('dialog')
  await expect(dialog.getByText(`Send to ${v.cartName}?`)).toBeVisible()
  await dialog.getByRole('button', { name: 'Send now' }).click()
  // Firebase refuses the made-up ID, so 0 of 1 went through; the page says why.
  await expect(page.getByRole('status').filter({ hasText: 'of 1 phone (1 cart)' })).toBeVisible({ timeout: 30_000 })
  await expect(page.getByPlaceholder('e.g. Platform fee due')).toHaveValue('')

  await page.goto('/actions')
  await expect(page.getByRole('row').filter({ hasText: 'Sent message to vendors' }).filter({ hasText: v.cartName }).first()).toBeVisible()
})

test('ADM-065 Area alerts: a vendor alert shows with its sender, reports and status, and the reason filter hides it', async ({ page }) => {
  const sender = await onboardVendor({ cartName: `QA-Alert ${Date.now() % 1e5}` })
  const near = await onboardVendor({ cartName: `QA-Near ${Date.now() % 1e5}` })
  const a = await call('POST', `/carts/area-alerts/${sender.cartId}`, { token: sender.token, body: { reason: 'EVICTION' } })
  expect(a.status, a.body.message).toBe(201)
  const id = a.body.data._id
  // The other cart (same spot) sees it too: 2 reports.
  const mine = (await call('GET', `/carts/area-alerts/${near.cartId}`, { token: near.token })).body.data
  const seen = mine.find((x) => x._id === id)
  expect((await call('POST', `/carts/area-alerts/${near.cartId}/confirm/${seen._id}`, { token: near.token })).status).toBe(200)

  await signIn(page)
  await page.goto('/area-alerts?range=today')
  const row = page.getByRole('row').filter({ hasText: sender.cartName })
  await expect(row).toHaveCount(1, { timeout: 30_000 })
  await expect(row).toContainText('Eviction drive')
  await expect(row).toContainText('Showing now')
  await expect(row.getByRole('cell').nth(2)).toHaveText('2')
  // The map's legend doubles as a filter.
  await page.getByRole('button', { name: /^Eviction drive/ }).click()
  await expect(row).toHaveCount(0)
  await page.getByRole('button', { name: /^Eviction drive/ }).click()
  await expect(row).toHaveCount(1)
})

test('ADM-066 notifications: a new cart pops up live as a toast and on the bell; opening it marks it read', async ({ page }) => {
  await signIn(page)
  await page.goto('/notifications')
  await expect(page.locator('header').getByRole('heading', { level: 1, name: 'Notifications' })).toBeVisible()
  // Give the socket time to join the admins room before the event.
  await page.waitForTimeout(2000)
  const before = await unread(page)

  const name = `QA-Live ${Date.now() % 1e5}`
  await onboardVendor({ cartName: name })
  const toast = page.getByRole('status').filter({ hasText: `New cart · ${name}` })
  await expect(toast).toBeVisible({ timeout: 15_000 })
  await expect.poll(() => unread(page)).toBe(before + 1)
  const item = page.getByRole('button').filter({ hasText: `New cart · ${name}` }).filter({ has: page.getByLabel('Unread') })
  await expect(item).toBeVisible()
  await expect(page).toHaveTitle(new RegExp(`^\\(${before + 1}\\) `))

  await item.click()
  await expect(page).toHaveURL(/\/restaurants\?cart=/)
  await expect.poll(() => unread(page)).toBe(before)
  // Read on the server too: a reload keeps it read.
  await page.goto('/notifications')
  await expect(page.getByRole('button').filter({ hasText: `New cart · ${name}` }).first()).toBeVisible()
  await expect(page.getByRole('button').filter({ hasText: `New cart · ${name}` }).filter({ has: page.getByLabel('Unread') })).toHaveCount(0)
})

test('ADM-067 Mark all read clears the bell, the sidebar badge and the tab title', async ({ page }) => {
  await onboardVendor({ cartName: `QA-Unread ${Date.now() % 1e5}` })
  await signIn(page)
  // The list loads on open and again once the live socket joins; let both land first.
  const joined = page.waitForResponse((r) => /\/admin\/notifications(\?|$)/.test(r.url()), { timeout: 20_000 })
  await page.goto('/notifications')
  await joined
  await page.waitForTimeout(2000)
  await expect.poll(() => unread(page)).toBeGreaterThan(0)
  const saved = page.waitForResponse((r) => r.url().includes('/admin/notifications/read'))
  await page.getByRole('button', { name: 'Mark all read' }).click()
  await saved
  for (const fresh of [false, true]) {
    if (fresh) await page.reload()
    await expect(bell(page), `reloaded: ${fresh}`).toHaveAttribute('aria-label', 'Notifications')
    await expect(page.getByRole('link', { name: 'Notifications', exact: true })).toBeVisible()
    await expect(page).not.toHaveTitle(/^\(\d+\) /)
  }
})

test('ADM-068 the sidebar to-do badges match /admin/todo, and Platform Health lists every check', async ({ page }) => {
  await signIn(page)
  const todo = (await call('GET', '/admin/todo', { token: admin })).body.data
  for (const [label, key] of [['Collections', 'collections'], ['Moderation', 'moderation'], ['Dishes', 'dishes']]) {
    const n = todo[key]
    const name = n > 0 ? `${label} ${n > 99 ? '99+' : n}` : label
    await expect(page.getByRole('link', { name, exact: true }), label).toBeVisible()
  }
  const health = (await call('GET', '/admin/overview?range=today', { token: admin })).body.data.health
  expect(health.length).toBeGreaterThan(0)
  const card = page.locator('div.rise.rounded-2xl').filter({ has: page.getByRole('heading', { name: 'Platform Health', exact: true }) })
  for (const h of health) await expect(card.getByText(h.label, { exact: true }), h.key).toBeVisible()
  await expect(card.getByText('Database', { exact: true }).locator('xpath=../..')).toContainText('OK')
})
