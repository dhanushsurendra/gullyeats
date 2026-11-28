import 'package:flutter/foundation.dart';
import 'package:ordering/core/utils/compress_image.dart';
import 'package:flutter/material.dart';
import 'package:ordering/core/widgets/skeleton.dart';
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';

import 'package:ordering/core/theme/app_colors.dart';
import 'package:ordering/core/theme/app_text_styles.dart';
import 'package:ordering/l10n/l10n.dart';
import 'package:ordering/core/utils/preview_width.dart';

/// A tappable cart-photo preview + camera launcher.
///
/// Shows [existingImageUrl] until the vendor captures a new photo, at which
/// point the local file preview takes over. Camera-only by design — no
/// gallery picker — matching the existing cart-verification flow.
class CartPhotoField extends StatefulWidget {
  final String? existingImageUrl;
  final ValueChanged<XFile> onPhotoCaptured;

  const CartPhotoField({
    super.key,
    required this.existingImageUrl,
    required this.onPhotoCaptured,
  });

  @override
  State<CartPhotoField> createState() => _CartPhotoFieldState();
}

class _CartPhotoFieldState extends State<CartPhotoField> {
  XFile? _newPhoto;
  bool _isOpeningCamera = false;

  Future<void> _openCamera() async {
    setState(() => _isOpeningCamera = true);

    final status = kIsWeb
        // Safari asks for the camera itself when it opens.
        ? PermissionStatus.granted
        : await Permission.camera.request();

    if (status.isDenied || status.isPermanentlyDenied) {
      if (!mounted) return;
      setState(() => _isOpeningCamera = false);

      if (status.isPermanentlyDenied) {
        _showSettingsDialog();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.cameraPermissionRequired)),
        );
      }
      return;
    }

    final photo = await pickPhoto(ImageSource.camera);

    if (!mounted) return;
    setState(() => _isOpeningCamera = false);

    if (photo != null) {
      setState(() => _newPhoto = photo);
      widget.onPhotoCaptured(photo);
    }
  }

  void _showSettingsDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(context.l10n.cameraPermission),
        content: Text(
          context.l10n.cameraAccessDenied,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(context.l10n.cancel),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              openAppSettings();
            },
            child: Text(context.l10n.openSettings),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final hasNewPhoto = _newPhoto != null;
    final hasExistingPhoto = !hasNewPhoto &&
        widget.existingImageUrl != null &&
        widget.existingImageUrl!.isNotEmpty;

    return GestureDetector(
      onTap: _isOpeningCamera ? null : _openCamera,
      child: Stack(
        children: [
          Container(
            height: 180,
            width: double.infinity,
            clipBehavior: Clip.hardEdge,
            decoration: BoxDecoration(
              color: AppColors.grey100,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.grey200),
            ),
            child: hasNewPhoto
                ? pickedImage(
                    _newPhoto!,
                    fit: BoxFit.cover,
                    width: double.infinity,
                    cacheWidth: previewWidth(context),
                  )
                : hasExistingPhoto
                    ? Image.network(
                        widget.existingImageUrl!,
                        // Decode at screen width, not the full 1600px upload.
                        cacheWidth: previewWidth(context),
                        fit: BoxFit.cover,
                        width: double.infinity,
                        loadingBuilder: (context, child, progress) {
                          if (progress == null) return child;
                          return const Shimmer(child: Bone(radius: 0));
                        },
                        errorBuilder: (context, error, stackTrace) => _placeholder(),
                      )
                    : _placeholder(),
          ),
          Positioned(
            right: 12,
            bottom: 12,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _isOpeningCamera
                      ? const SizedBox(
                          height: 12,
                          width: 12,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.camera_alt_rounded, color: Colors.white, size: 14),
                  const SizedBox(width: 6),
                  Text(
                    hasNewPhoto || hasExistingPhoto ? context.l10n.changePhoto : context.l10n.addPhoto,
                    style: AppTextStyles.caption.copyWith(
                      color: AppColors.white,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _placeholder() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(Icons.storefront_rounded, size: 40, color: AppColors.grey400),
        const SizedBox(height: 8),
        Text(
          context.l10n.tapToAddCartPhoto,
          style: AppTextStyles.caption.copyWith(color: AppColors.grey400),
        ),
      ],
    );
  }
}