import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

/// A poster ready to upload.
typedef PosterJpg = ({Uint8List bytes, int width, int height});

/// Turns a poster (usually a PNG from Gemini) into a JPG, which is several
/// times smaller, so the website's carousel loads fast on mobile data.
/// Runs in the background so the app doesn't freeze (except in a browser).
Future<PosterJpg> posterToJpg(Uint8List bytes) => compute(convertPoster, bytes);

/// The conversion itself; use [posterToJpg] in the app.
PosterJpg convertPoster(Uint8List bytes) {
  img.Image? picture;
  try {
    picture = img.decodeImage(bytes);
  } catch (_) {
    // Damaged file: handled below, like an unknown format.
  }
  if (picture == null) {
    throw Exception('This picture could not be read. Use a JPG or PNG.');
  }
  // Photos can be stored sideways with a "rotate me" note; apply it.
  picture = img.bakeOrientation(picture);
  final isJpg = bytes.length > 2 && bytes[0] == 0xFF && bytes[1] == 0xD8;
  if (isJpg) {
    return (bytes: bytes, width: picture.width, height: picture.height);
  }
  // JPG has no transparency: put see-through parts on white, not black.
  final page = img.Image(width: picture.width, height: picture.height);
  img.fill(page, color: img.ColorRgb8(255, 255, 255));
  img.compositeImage(page, picture);
  return (
    bytes: img.encodeJpg(page, quality: 85),
    width: page.width,
    height: page.height,
  );
}
