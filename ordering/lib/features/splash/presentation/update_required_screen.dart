import 'package:flutter/material.dart';
import 'package:ordering/core/theme/app_colors.dart';
import 'package:ordering/core/theme/app_gaps.dart';
import 'package:ordering/core/theme/app_text_styles.dart';
import 'package:ordering/core/widgets/app_button.dart';
import 'package:ordering/core/widgets/app_footer.dart';
import 'package:ordering/core/widgets/app_logo.dart';
import 'package:ordering/core/widgets/base_screen.dart';
import 'package:ordering/l10n/l10n.dart';
import 'package:url_launcher/url_launcher.dart';

/// Shown instead of the app when the server no longer supports this build
/// (see AppUpdate.requiredStoreUrl). The only way on is updating.
class UpdateRequiredScreen extends StatelessWidget {
  final String storeUrl;

  const UpdateRequiredScreen({super.key, required this.storeUrl});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return BaseScreen(
      showBackButton: false,
      header: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const AppLogo(),
          AppGaps.h40,
          Text(l10n.updateRequiredTitle, style: AppTextStyles.heading1),
          AppGaps.h4,
          Text(
            l10n.updateRequiredBody,
            style: AppTextStyles.body.copyWith(color: AppColors.grey400),
          ),
        ],
      ),
      bottomNavigationBar: AppFooter(
        children: [
          AppButton(
            label: l10n.updateNowCaps,
            onPressed: () => launchUrl(
              Uri.parse(storeUrl),
              mode: LaunchMode.externalApplication,
            ),
          ),
        ],
      ),
      child: const SizedBox.shrink(),
    );
  }
}
