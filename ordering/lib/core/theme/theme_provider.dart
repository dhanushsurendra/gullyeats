import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:ordering/core/utils/web_page.dart';

import 'app_colors.dart';

/// Light or dark theme, saved on the device. Dark is the default.
class ThemeProvider extends ChangeNotifier {
  static const _key = 'darkTheme';

  bool get dark => AppColors.dark;

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    AppColors.dark = prefs.getBool(_key) ?? true;
    setPageColor(AppColors.dark);
  }

  Future<void> setDark(bool value) async {
    AppColors.dark = value;
    setPageColor(value);
    notifyListeners();
    // Screens read AppColors directly (many through const widgets), so a
    // theme change alone would not repaint them: rebuild every element.
    void rebuild(Element e) {
      e.markNeedsBuild();
      e.visitChildren(rebuild);
    }

    WidgetsBinding.instance.rootElement?.visitChildren(rebuild);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_key, value);
  }
}
