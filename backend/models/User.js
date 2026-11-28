const mongoose = require('mongoose')
const generateUserId = require('../utils/generateUserId')

const userSchema = new mongoose.Schema(
  {
    userId: {
      type: String,
      unique: true,
      index: true,
    },
    cartId: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'Cart',
      required: function () {
        return this.role === 'staff'
      },
    },
    phoneNumber: {
      type: String,
      required: true,
      unique: true,
      index: true,
    },
    email: {
      type: String,
      lowercase: true,
      trim: true,
      unique: true,
      sparse: true,
      index: true,
    },
    name: { type: String, trim: true },
    role: {
      type: String,
      enum: ['vendor', 'staff', 'admin'],
      required: true,
    },
    pinHash: {
      type: String,
      select: false,
    },
    isVerified: {
      type: Boolean,
      default: false,
    },
    // Set when a GullyEats admin disables a vendor: they can't log in, and
    // their carts are suspended.
    disabledAt: { type: Date, default: null },
    // Firebase Installation IDs of the phones logged in as this user, for
    // push notifications (see utils/push.js).
    pushIds: { type: [String], select: false },
    // Browser push subscriptions of the vendor web app (iPhone vendors, who
    // have no Android app), sent alongside pushIds by utils/push.js.
    webPushSubs: {
      type: [{ _id: false, endpoint: String, keys: { p256dh: String, auth: String } }],
      select: false,
    },
    otpHash: String,
    otpExpiresAt: Date,
  },
  { timestamps: true },
)

userSchema.pre('save', async function () {
  if (!this.userId) {
    let isUnique = false

    while (!isUnique) {
      const newId = generateUserId(this.role)

      const existing = await this.constructor.findOne({ userId: newId })

      if (!existing) {
        this.userId = newId
        isUnique = true
      }
    }
  }
})

module.exports = mongoose.model('User', userSchema)
