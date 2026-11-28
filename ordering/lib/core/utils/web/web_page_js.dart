import 'dart:js_interop';
import 'dart:js_interop_unsafe';

/// Safari paints the status bar from the page, not the app, so the page
/// follows the theme (AppColors.background), or the top shows a white band.
void setPageColor(bool dark) => globalContext.callMethod(
  'gullyPageColor'.toJS,
  (dark ? '#0C0C0E' : '#FFFFFF').toJS,
);
