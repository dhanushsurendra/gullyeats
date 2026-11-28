import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:image_picker/image_picker.dart';

/// Opens the camera or gallery. On the web (iPhone vendors) the browser
/// shrinks the photo here, since the native compressor below is Android-only.
Future<XFile?> pickPhoto(ImageSource source) => ImagePicker().pickImage(
  source: source,
  preferredCameraDevice: CameraDevice.rear,
  imageQuality: 90,
  maxWidth: kIsWeb ? 1600 : null,
);

/// A picked photo's preview: a file on Android, its blob URL on the web.
Widget pickedImage(
  XFile photo, {
  BoxFit? fit,
  double? width,
  double? height,
  int? cacheWidth,
}) => kIsWeb
    ? Image.network(photo.path, fit: fit, width: width, height: height, cacheWidth: cacheWidth)
    : Image.file(File(photo.path), fit: fit, width: width, height: height, cacheWidth: cacheWidth);

/// The upload's content type: always JPEG after [compressImage] on Android;
/// on the web, whatever the browser produced (JPEG or PNG from Safari).
String photoType(XFile photo) =>
    kIsWeb ? (photo.mimeType ?? 'image/jpeg') : 'image/jpeg';

Future<XFile> compressImage(XFile file) async {
  if (kIsWeb) return file; // already shrunk by pickPhoto
  final directory = File(file.path).parent.path;
  final fileName =
      '${DateTime.now().millisecondsSinceEpoch}_compressed.jpg';

  final targetPath = '$directory/$fileName';

  final result = await FlutterImageCompress.compressAndGetFile(
    file.path,
    targetPath,
    minWidth: 1600,
    minHeight: 1600,
    quality: 85,
    format: CompressFormat.jpeg,
  );

  // If the image can't be compressed, upload the original.
  return result ?? file;
}
