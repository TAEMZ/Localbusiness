import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;

/// Shared Cloudinary uploader used by listing photos, photo reviews, and
/// business verification document submissions.
class CloudinaryService {
  CloudinaryService._();

  static const _cloudName = 'da7hlicdz';
  static const _uploadPreset = 'cloudinary';

  static Future<String> uploadImage(
    File file, {
    String folder = 'local_business_app',
  }) async {
    final uri =
        Uri.parse('https://api.cloudinary.com/v1_1/$_cloudName/image/upload');
    final request = http.MultipartRequest('POST', uri)
      ..fields['upload_preset'] = _uploadPreset
      ..fields['folder'] = folder
      ..files.add(await http.MultipartFile.fromPath('file', file.path));

    final response = await request.send();
    final body = await response.stream.bytesToString();
    if (response.statusCode != 200) {
      throw Exception('Image upload failed (${response.statusCode})');
    }
    final decoded = json.decode(body) as Map<String, dynamic>;
    final url = decoded['secure_url']?.toString();
    if (url == null || url.isEmpty) {
      throw Exception('Upload succeeded without returning an image URL');
    }
    return url;
  }

  static Future<List<String>> uploadMultiple(
    List<File> files, {
    String folder = 'local_business_app',
  }) async {
    final urls = <String>[];
    for (final file in files) {
      urls.add(await uploadImage(file, folder: folder));
    }
    return urls;
  }
}
