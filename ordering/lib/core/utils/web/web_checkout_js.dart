import 'dart:js_interop';
import 'dart:js_interop_unsafe';

/// Opens Razorpay Checkout.js with the same options as the Android SDK.
/// [onSuccess] gets razorpay_payment_id / _order_id / _signature; [onDismiss]
/// runs when the vendor closes it (failed attempts are retried inside it).
void openWebCheckout(
  Map<String, dynamic> options, {
  required void Function(Map<String, dynamic> response) onSuccess,
  required void Function() onDismiss,
}) {
  final opts = options.jsify() as JSObject;
  opts['handler'] = ((JSAny r) =>
      onSuccess((r.dartify() as Map).cast<String, dynamic>())).toJS;
  final modal = JSObject();
  modal['ondismiss'] = onDismiss.toJS;
  opts['modal'] = modal;
  final ctor = globalContext['Razorpay'] as JSFunction;
  ctor.callAsConstructor<JSObject>(opts).callMethod('open'.toJS);
}
