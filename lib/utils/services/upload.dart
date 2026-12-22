import 'dart:async';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:mime/mime.dart';
import 'package:path/path.dart' as path;

import '../../config/constants/app_constants.dart';
import 'api_client.dart';
import 'photo_shrink.dart';

/// Uploads photos and videos to UploadThing.
///
/// The app never holds the UploadThing key: it asks the backend (as the
/// logged-in admin) for a one-time upload link, then sends the file there.
class UploadDownload {
  /// Makes a picked photo smaller (see [shrinkPhoto]), uploads it and returns
  /// its public URL. Throws an Exception with a readable message if it fails.
  /// A small copy for the website's cards is uploaded afterwards, in the background.
  static Future<String> uploadPhoto(XFile file) async {
    final bytes = await file.readAsBytes();
    final fileName = path.basename(
      file.name.isNotEmpty ? file.name : file.path,
    );
    final name = path.basenameWithoutExtension(fileName);
    final small = await shrinkPhoto(bytes);
    final String url;
    if (small != null) {
      url = await uploadBytes(small, '$name.webp', 'image/webp');
    } else {
      final mimeType =
          file.mimeType ?? lookupMimeType(fileName) ?? 'image/jpeg';
      url = await uploadBytes(bytes, fileName, mimeType);
    }
    unawaited(_uploadCardCopy(small ?? bytes, url, name));
    return url;
  }

  /// Uploads the small copy of the photo at [url] and tells the backend about it.
  /// Never fails: without a copy the website simply shows the full photo.
  static Future<void> _uploadCardCopy(
    Uint8List bytes,
    String url,
    String name,
  ) async {
    try {
      final copy = await cardCopy(bytes);
      if (copy == null) return;
      final copyUrl = await uploadBytes(copy, '$name-card.webp', 'image/webp');
      await ApiClient.post(ApiUrls.photoThumbs, {'url': url, 'thumb': copyUrl});
    } catch (_) {
      // Only the card copy is missing; the photo itself was uploaded.
    }
  }

  /// Uploads a file that is in memory, exactly as it is.
  static Future<String> uploadBytes(
    Uint8List bytes,
    String fileName,
    String mimeType,
  ) async {
    // 1. Ask the backend for a one-time upload link.
    final presign = await ApiClient.post(ApiUrls.uploadPresign, {
      'name': fileName,
      'size': bytes.length,
      'type': mimeType,
    });
    if (presign is! Map || presign['url'] == null) {
      final msg = presign is Map ? presign['message'] : null;
      throw Exception(msg ?? 'Could not start the upload. Try again.');
    }

    // 2. Send the file to that link (field order matters for the storage service).
    final request = http.MultipartRequest('POST', Uri.parse(presign['url']));
    final Map fields = presign['fields'] ?? {};
    fields.forEach(
      (key, value) => request.fields[key.toString()] = value.toString(),
    );
    request.files.add(
      http.MultipartFile.fromBytes(
        'file',
        bytes,
        filename: fileName,
        contentType: http.MediaType.parse(mimeType),
      ),
    );
    final response = await request.send();
    if (response.statusCode != 204 &&
        response.statusCode != 201 &&
        response.statusCode != 200) {
      throw Exception('Upload failed (${response.statusCode}). Try again.');
    }

    // 3. Public link to the uploaded file, once it can be opened.
    final url = presign['file_url'] as String;
    await _waitUntilReady(url);
    return url;
  }

  /// UploadThing can take a moment to serve a file after the upload finishes.
  /// Showing it before then gives a broken picture that stays broken, so wait
  /// (up to ~15 seconds) until the link answers.
  static Future<void> _waitUntilReady(String url) async {
    for (int i = 0; i < 20; i++) {
      try {
        final res = await http
            .head(Uri.parse(url))
            .timeout(const Duration(seconds: 5));
        if (res.statusCode == 200) return;
      } catch (_) {
        // not reachable yet: try again
      }
      await Future.delayed(const Duration(milliseconds: 750));
    }
  }
}
