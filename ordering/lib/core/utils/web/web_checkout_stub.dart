void openWebCheckout(
  Map<String, dynamic> options, {
  required void Function(Map<String, dynamic> response) onSuccess,
  required void Function() onDismiss,
}) =>
    throw UnsupportedError('Web checkout runs only in the web build');
