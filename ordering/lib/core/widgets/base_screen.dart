import 'package:flutter/material.dart';
import 'package:ordering/core/theme/app_colors.dart';
import 'package:ordering/core/theme/app_gaps.dart';
import 'package:ordering/core/theme/app_padding.dart';
import 'package:ordering/core/theme/app_text_styles.dart';
import 'package:ordering/core/widgets/app_back_button.dart';

class BaseScreen extends StatelessWidget {
  final String? title;
  final String? subtitle;
  final Widget child;
  final VoidCallback? onBack;
  final bool centerContent;
  final Widget? header;
  final bool expandToFullHeight;
  final bool showBackButton;
  final Widget? bottomNavigationBar;

  /// Space between the header and the content (the Orders screen packs it tighter).
  final double headerGap;

  const BaseScreen({
    super.key,
    this.title,
    this.subtitle,
    required this.child,
    this.onBack,
    this.expandToFullHeight = false,
    this.centerContent = false,
    this.header,
    this.showBackButton = true,
    this.bottomNavigationBar,
    this.headerGap = 32,
  });

  Widget _buildHeader() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (header != null)
          header!
        else ...[
          if (title != null)
            Text(title!, style: AppTextStyles.heading1),
          if (subtitle != null && subtitle!.isNotEmpty) ...[
            AppGaps.h4,
            Text(
              subtitle!,
              style: AppTextStyles.body.copyWith(
                color: AppColors.grey400,
              ),
            ),
          ],
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: expandToFullHeight
            ? Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 500),
                  child: _buildExpanded(),
                ),
              )
            : SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: AppPadding.screen.add(
                  EdgeInsets.only(bottom: bottomInset + 80),
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 500),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (showBackButton && onBack != null) ...[
                          AppBackButton(onPressed: onBack),
                          AppGaps.h16,
                        ],

                        _buildHeader(),

                        SizedBox(height: headerGap),

                        child,
                      ],
                    ),
                  ),
                ),
              ),
      ),
      bottomNavigationBar: bottomNavigationBar == null
          ? null
          // Same max width as the body so footer buttons don't stretch on tablets.
          : Center(
              heightFactor: 1,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 500),
                child: bottomNavigationBar,
              ),
            ),
    );
  }

  // The header, then the child filling the rest of the height. Short windows
  // (keyboard open on small phones, split screen) would squeeze the child to
  // nothing, so there the child gets the full height and the header scrolls
  // away. Both cases are the same widgets with only the child's height
  // changing, so the child is never rebuilt: text typed in it survives the
  // keyboard opening and closing.
  Widget _buildExpanded() {
    const pad = AppPadding.screen;
    return CustomScrollView(
      // The child often scrolls itself; it, not this, takes the primary controller.
      primary: false,
      slivers: [
        SliverPadding(
          padding: pad.copyWith(bottom: 0),
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (showBackButton && onBack != null) ...[
                  AppBackButton(onPressed: onBack),
                  AppGaps.h16,
                ],
                _buildHeader(),
                SizedBox(height: headerGap),
              ],
            ),
          ),
        ),
        SliverPadding(
          padding: pad.copyWith(top: 0),
          sliver: SliverLayoutBuilder(
            builder: (context, c) {
              final full = c.viewportMainAxisExtent;
              final height = full < _minExpandedHeight
                  ? full - pad.vertical
                  : full - c.precedingScrollExtent - pad.bottom;
              return SliverToBoxAdapter(
                child: SizedBox(height: height < 0 ? 0 : height, child: child),
              );
            },
          ),
        ),
      ],
    );
  }
}

const double _minExpandedHeight = 480;