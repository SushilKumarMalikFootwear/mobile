import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

/// Longest side of an uploaded photo: sharp when zoomed in, still quick to load.
const maxPhotoSide = 1500;

// Photos should end up below this. One that already is, is left alone: saving
// it again would only lose quality.
const _targetBytes = 200 * 1024;

/// Makes a product or website photo smaller before it is uploaded. The shape is
/// kept (nothing is cropped or stretched) and small photos are not enlarged.
/// The result is WebP: about half the size of a JPG that looks the same, and
/// cut-outs stay see-through.
///
/// Returns null when the photo should be uploaded as it is: already small, or
/// a format that can't be read here (HEIC) or may be animated (GIF).
/// Runs in the background so the app doesn't freeze (except in a browser).
Future<Uint8List?> shrinkPhoto(Uint8List bytes) =>
    compute(shrinkPhotoNow, bytes);

/// Longest side of the small copy the website shows on product cards and
/// category tiles: sharp on a phone's card (about 500 screen dots), a tenth
/// of the full photo's size.
const cardPhotoSide = 600;

/// The small card copy of a photo (WebP), or null when the photo is already
/// that small or can't be read here.
Future<Uint8List?> cardCopy(Uint8List bytes) => compute(cardCopyNow, bytes);

/// The work itself; use [cardCopy] in the app.
Uint8List? cardCopyNow(Uint8List bytes) {
  img.Image? photo;
  try {
    final decoder = img.findDecoderForData(bytes);
    if (decoder == null || decoder is img.GifDecoder) return null;
    photo = decoder.decode(bytes);
  } catch (_) {
    return null;
  }
  if (photo == null || photo.numFrames > 1) return null;
  final longest = math.max(photo.width, photo.height);
  if (longest <= cardPhotoSide) return null;

  photo = img.bakeOrientation(photo);
  photo = photo.convert(format: img.Format.uint8, numChannels: 4);
  final seeThrough = photo.any((p) => p.a < 255);
  final scale = cardPhotoSide / longest;
  photo = _resize(
    photo,
    math.max(1, (photo.width * scale).round()),
    math.max(1, (photo.height * scale).round()),
  );
  if (!seeThrough) photo = photo.convert(numChannels: 3);
  return _webp(photo, 80);
}

/// The work itself; use [shrinkPhoto] in the app.
Uint8List? shrinkPhotoNow(Uint8List bytes) {
  img.Image? photo;
  try {
    final decoder = img.findDecoderForData(bytes);
    if (decoder == null || decoder is img.GifDecoder) return null;
    photo = decoder.decode(bytes);
  } catch (_) {
    // Damaged or unusual file: uploaded as it is.
  }
  if (photo == null || photo.numFrames > 1) return null;

  final longest = math.max(photo.width, photo.height);
  if (longest <= maxPhotoSide && bytes.length <= _targetBytes) return null;

  // Photos can be stored sideways with a "rotate me" note; apply it.
  photo = img.bakeOrientation(photo);
  // One plain format, whatever the file used (palette, 16 bits, grey).
  photo = photo.convert(format: img.Format.uint8, numChannels: 4);
  final seeThrough = photo.any((p) => p.a < 255);

  if (longest > maxPhotoSide) {
    final scale = maxPhotoSide / longest;
    photo = _resize(
      photo,
      math.max(1, (photo.width * scale).round()),
      math.max(1, (photo.height * scale).round()),
    );
  }

  if (!seeThrough) photo = photo.convert(numChannels: 3);
  var small = _webp(photo, 85);
  // Very detailed photo: slightly lower quality, which is still hard to see.
  if (small.length > _targetBytes) small = _webp(photo, 75);
  if (longest <= maxPhotoSide && small.length >= bytes.length) return null;
  return small;
}

// Method 2 is several times faster than the default and hardly any bigger.
Uint8List _webp(img.Image photo, int quality) => img.encodeWebP(
  photo,
  lossless: false,
  quality: quality,
  method: 2,
  exact: false,
);

/// Scales a 4-channel photo down with the Lanczos filter, the usual choice for
/// photos. The image package's own copyResize leaves jagged edges.
img.Image _resize(img.Image photo, int width, int height) {
  final w = photo.width, h = photo.height;
  final src = photo.getBytes(order: img.ChannelOrder.rgba);

  // Colours are weighted by how solid each pixel is. Otherwise the hidden colour
  // of see-through pixels (often black) leaves a dark line around the shoe.
  final across = _weights(w, width);
  final half = Float32List(width * h * 4);
  for (var y = 0, o = 0; y < h; y++) {
    for (final (first, weights) in across) {
      var r = 0.0, g = 0.0, b = 0.0, a = 0.0;
      var i = (y * w + first) * 4;
      for (final weight in weights) {
        final solid = weight * src[i + 3];
        r += src[i] * solid;
        g += src[i + 1] * solid;
        b += src[i + 2] * solid;
        a += solid;
        i += 4;
      }
      half[o++] = r;
      half[o++] = g;
      half[o++] = b;
      half[o++] = a;
    }
  }

  final out = Uint8List(width * height * 4);
  var o = 0;
  for (final (first, weights) in _weights(h, height)) {
    for (var x = 0; x < width; x++) {
      var r = 0.0, g = 0.0, b = 0.0, a = 0.0;
      var i = (first * width + x) * 4;
      for (final weight in weights) {
        r += half[i] * weight;
        g += half[i + 1] * weight;
        b += half[i + 2] * weight;
        a += half[i + 3] * weight;
        i += width * 4;
      }
      if (a >= 0.5) {
        out[o] = (r / a).round().clamp(0, 255);
        out[o + 1] = (g / a).round().clamp(0, 255);
        out[o + 2] = (b / a).round().clamp(0, 255);
        out[o + 3] = a.round().clamp(0, 255);
      }
      o += 4;
    }
  }
  return img.Image.fromBytes(
    width: width,
    height: height,
    bytes: out.buffer,
    numChannels: 4,
  );
}

/// For each new pixel along one side: the first old pixel it is made from, and
/// how much that one and the following ones count (adding up to 1).
List<(int, Float64List)> _weights(int from, int to) {
  final scale = from / to;
  final reach = 3 * scale;
  double lanczos(double x) {
    if (x == 0) return 1;
    if (x.abs() >= 3) return 0;
    final p = math.pi * x;
    return 3 * math.sin(p) * math.sin(p / 3) / (p * p);
  }

  return List.generate(to, (i) {
    final centre = (i + 0.5) * scale;
    final first = math.max(0, (centre - reach).floor());
    final last = math.min(from, (centre + reach).ceil());
    final weights = Float64List(last - first);
    var sum = 0.0;
    for (var j = 0; j < weights.length; j++) {
      sum += weights[j] = lanczos((first + j + 0.5 - centre) / scale);
    }
    for (var j = 0; j < weights.length; j++) {
      weights[j] /= sum;
    }
    return (first, weights);
  });
}
