// Razorpay on the web build (iPhone vendors): razorpay_flutter is Android-only,
// so the web build opens Razorpay's own Checkout.js (loaded in web/index.html).
export 'web/web_checkout_stub.dart'
    if (dart.library.js_interop) 'web/web_checkout_js.dart';
