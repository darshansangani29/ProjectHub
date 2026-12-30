import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

import '../../core/config/cloudinary_config.dart';

class CloudinaryUploadResult {
  const CloudinaryUploadResult({
    required this.secureUrl,
    required this.publicId,
  });

  final String secureUrl;
  final String publicId;
}

class CloudinaryUploadService {
  CloudinaryUploadService({http.Client? client})
      : _client = client ?? http.Client();

  final http.Client _client;

  Future<CloudinaryUploadResult> uploadImage({
    required Uint8List bytes,
    required String fileName,
    void Function(int sentBytes, int totalBytes)? onProgress,
  }) {
    return _upload(
      resourceType: 'image',
      bytes: bytes,
      fileName: fileName,
      onProgress: onProgress,
    );
  }

  Future<CloudinaryUploadResult> uploadFile({
    required Uint8List bytes,
    required String fileName,
    required String contentType,
    void Function(int sentBytes, int totalBytes)? onProgress,
  }) {
    return _upload(
      resourceType: 'auto',
      bytes: bytes,
      fileName: fileName,
      contentType: contentType,
      onProgress: onProgress,
    );
  }

  Future<CloudinaryUploadResult> _upload({
    required String resourceType,
    required Uint8List bytes,
    required String fileName,
    String? contentType,
    void Function(int sentBytes, int totalBytes)? onProgress,
  }) async {
    if (!CloudinaryConfig.isConfigured) {
      throw StateError(
        'Cloudinary is not configured. Check cloudName and uploadPreset in cloudinary_config.dart.',
      );
    }

    final uri = Uri.parse(
      'https://api.cloudinary.com/v1_1/${CloudinaryConfig.cloudName.trim()}/$resourceType/upload',
    );

    final request = http.MultipartRequest('POST', uri)
      ..fields['upload_preset'] = CloudinaryConfig.uploadPreset.trim();

    final folder = CloudinaryConfig.folder.trim();
    if (folder.isNotEmpty) {
      request.fields['folder'] = folder;
    }

    final totalBytes = bytes.length;

    // Create a chunked stream to report progress chunks as they upload
    final progressStream = _trackProgress(bytes, onProgress);

    request.files.add(
      http.MultipartFile(
        'file',
        progressStream,
        totalBytes,
        filename: fileName,
        contentType: contentType == null || contentType.trim().isEmpty
            ? null
            : MediaType.parse(contentType),
      ),
    );

    final streamedResponse = await _client.send(request);
    final responseBody = await streamedResponse.stream.bytesToString();

    if (streamedResponse.statusCode < 200 ||
        streamedResponse.statusCode >= 300) {
      throw StateError(
          'Cloudinary upload failed (${streamedResponse.statusCode}): $responseBody');
    }

    final decoded = jsonDecode(responseBody);
    if (decoded is! Map<String, dynamic>) {
      throw StateError('Cloudinary upload returned invalid response.');
    }

    final secureUrl = (decoded['secure_url'] ?? '').toString();
    final publicId = (decoded['public_id'] ?? '').toString();

    if (secureUrl.trim().isEmpty || publicId.trim().isEmpty) {
      throw StateError(
          'Cloudinary upload response is missing secure_url/public_id.');
    }

    return CloudinaryUploadResult(secureUrl: secureUrl, publicId: publicId);
  }

  Stream<List<int>> _trackProgress(
    Uint8List bytes,
    void Function(int sentBytes, int totalBytes)? onProgress,
  ) async* {
    if (onProgress == null) {
      yield bytes;
      return;
    }

    const chunkSize = 64 * 1024; // 64 KB chunks for smooth progress steps
    final totalBytes = bytes.length;
    int sentBytes = 0;

    for (int i = 0; i < totalBytes; i += chunkSize) {
      final end = (i + chunkSize < totalBytes) ? i + chunkSize : totalBytes;
      final chunk = bytes.sublist(i, end);
      sentBytes += chunk.length;
      yield chunk;
      onProgress(sentBytes, totalBytes);
    }
  }
}
