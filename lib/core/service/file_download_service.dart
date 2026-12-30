import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import '../constants/app_constants.dart';
import '../storage/secure_storage_service.dart';

class DownloadedFileResult {
  final String displayPath;
  final String? uri;
  final String mimeType;

  const DownloadedFileResult({
    required this.displayPath,
    this.uri,
    required this.mimeType,
  });
}

class FileDownloadService {
  static const MethodChannel _channel =
      MethodChannel('com.example.placfy/downloads');

  final SecureStorageService _storage;

  FileDownloadService({SecureStorageService? storage})
      : _storage = storage ?? SecureStorageService();

  static String resolveUrl(String rawUrl) {
    final trimmed = rawUrl.trim();
    if (trimmed.isEmpty) return '';
    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      return trimmed;
    }
    final apiUri = Uri.parse(AppConstants.apiBaseUrl);
    final origin =
        '${apiUri.scheme}://${apiUri.host}${apiUri.hasPort ? ':${apiUri.port}' : ''}';
    return trimmed.startsWith('/') ? '$origin$trimmed' : '$origin/$trimmed';
  }

  static String mimeTypeForFile(String fileName) {
    final lower = fileName.toLowerCase();
    if (lower.endsWith('.pdf')) return 'application/pdf';
    if (lower.endsWith('.docx')) {
      return 'application/vnd.openxmlformats-officedocument.wordprocessingml.document';
    }
    if (lower.endsWith('.doc')) return 'application/msword';
    if (lower.endsWith('.xlsx')) {
      return 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';
    }
    if (lower.endsWith('.xls')) return 'application/vnd.ms-excel';
    if (lower.endsWith('.csv')) return 'text/csv';
    if (lower.endsWith('.txt')) return 'text/plain';
    if (lower.endsWith('.eml')) return 'message/rfc822';
    if (lower.endsWith('.png')) return 'image/png';
    if (lower.endsWith('.jpg') || lower.endsWith('.jpeg')) return 'image/jpeg';
    if (lower.endsWith('.webp')) return 'image/webp';
    if (lower.endsWith('.zip')) return 'application/zip';
    return 'application/octet-stream';
  }

  Future<DownloadedFileResult> downloadFile({
    required String rawUrl,
    required String fileName,
  }) async {
    final resolved = resolveUrl(rawUrl);
    if (resolved.isEmpty) {
      throw StateError('File URL is not available for this attachment.');
    }

    final targetUri = Uri.parse(resolved);
    final apiUri = Uri.parse(AppConstants.apiBaseUrl);
    final isApiHost = targetUri.host == apiUri.host;

    final headers = <String, dynamic>{};
    if (isApiHost || targetUri.host.contains('ngrok')) {
      headers[AppConstants.ngrokSkipHeader] = AppConstants.ngrokSkipHeaderValue;
    }
    if (isApiHost) {
      final token = await _storage.getAccessToken();
      if (token != null && token.isNotEmpty) {
        headers['Authorization'] = 'Bearer $token';
      }
      final entityId = await _storage.getActiveEntityId();
      if (entityId != null) {
        headers['X-Entity-Id'] = entityId.toString();
      }
    }

    final dio = Dio(
      BaseOptions(
        connectTimeout: const Duration(seconds: 20),
        receiveTimeout: const Duration(seconds: 60),
        followRedirects: true,
        responseType: ResponseType.bytes,
        headers: headers,
      ),
    );

    final response = await dio.get<List<int>>(resolved);
    final data = response.data;
    if (data == null || data.isEmpty) {
      throw StateError('Downloaded file is empty.');
    }

    final contentType = response.headers.value('content-type') ?? '';
    final mimeType =
        contentType.isNotEmpty && !contentType.contains('octet-stream')
            ? contentType.split(';').first.trim()
            : mimeTypeForFile(fileName);

    final bytes = Uint8List.fromList(data);

    if (!kIsWeb && Platform.isAndroid) {
      final result = await _channel.invokeMapMethod<String, dynamic>(
        'saveToDownloads',
        {
          'fileName': fileName,
          'bytes': bytes,
          'mimeType': mimeType,
        },
      );
      if (result == null) {
        throw StateError('Failed to save file to Downloads.');
      }
      return DownloadedFileResult(
        displayPath: result['path']?.toString() ?? 'Downloads/$fileName',
        uri: result['uri']?.toString(),
        mimeType: result['mimeType']?.toString() ?? mimeType,
      );
    }

    final safeName = fileName.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');
    final file = File('${Directory.systemTemp.path}${Platform.pathSeparator}$safeName');
    await file.writeAsBytes(bytes, flush: true);
    return DownloadedFileResult(
      displayPath: file.path,
      uri: null,
      mimeType: mimeType,
    );
  }

  static Future<bool> openFile({
    required String uri,
    required String mimeType,
  }) async {
    if (kIsWeb || !Platform.isAndroid) return false;
    final opened = await _channel.invokeMethod<bool>(
      'openContentUri',
      {
        'uri': uri,
        'mimeType': mimeType,
      },
    );
    return opened ?? false;
  }
}
