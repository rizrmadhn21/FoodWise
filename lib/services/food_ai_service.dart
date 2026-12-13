import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class FoodAIException implements Exception {
  const FoodAIException(this.message);

  final String message;

  @override
  String toString() => message;
}

String getFoodAIErrorMessage(FunctionException error) {
  dynamic details = error.details;

  if (details is String) {
    try {
      details = jsonDecode(details);
    } catch (_) {
      details = null;
    }
  }

  if (details is Map) {
    final code = details['code'];

    switch (code) {
      case 'DAILY_QUOTA_EXCEEDED':
        return 'Kuota AI hari ini sudah habis. Silakan coba lagi setelah kuota diperbarui.';

      case 'RATE_LIMIT_EXCEEDED':
        return 'Permintaan AI terlalu banyak dalam waktu singkat. Silakan coba beberapa saat lagi.';

      case 'AI_SERVICE_UNAVAILABLE':
        return 'Layanan AI sedang mengalami gangguan. Silakan coba lagi nanti.';

      case 'AI_REQUEST_TIMEOUT':
        return 'AI membutuhkan waktu terlalu lama untuk merespons. Silakan coba lagi.';

      case 'AI_UPSTREAM_ERROR':
        return 'Gemini gagal memproses permintaan. Silakan coba lagi nanti.';
    }

    // Fallback jika backend mengirim pesan error tanpa kode.
    final errorMessage = details['error'];
    if (errorMessage is String && errorMessage.trim().isNotEmpty) {
      return errorMessage;
    }
  }

  if (error.status == 401 || error.status == 403) {
    return 'Sesi akun tidak valid. Silakan login kembali.';
  }

  if (error.status == 429) {
    return 'Penggunaan AI sedang mencapai batas kuota. Silakan coba lagi nanti.';
  }

  if (error.status == 503) {
    return 'Layanan AI sedang tidak tersedia. Silakan coba lagi nanti.';
  }

  if (error.status == 504) {
    return 'AI membutuhkan waktu terlalu lama untuk merespons. Silakan coba lagi.';
  }

  if (error.status == 546) {
    return 'Server AI sedang kelebihan beban. Silakan coba beberapa saat lagi.';
  }

  return 'AI gagal memproses permintaan. Periksa koneksi dan coba lagi.';
}

class FoodAIItem {
  const FoodAIItem({
    required this.name,
    required this.confidence,
    required this.categorySuggestion,
    required this.storageAdvice,
    required this.visibleCondition,
  });

  final String name;
  final double confidence;
  final String categorySuggestion;
  final String storageAdvice;
  final String visibleCondition;

  factory FoodAIItem.fromJson(Map<String, dynamic> json) {
    return FoodAIItem(
      name: json['name'] as String,
      confidence: (json['confidence'] as num).toDouble(),
      categorySuggestion: json['category_suggestion'] as String,
      storageAdvice: json['storage_advice'] as String,
      visibleCondition: json['visible_condition'] as String,
    );
  }
}

class FoodAIResult {
  const FoodAIResult({
    required this.isFoodRelated,
    required this.message,
    required this.items,
  });

  final bool isFoodRelated;
  final String message;
  final List<FoodAIItem> items;

  factory FoodAIResult.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'];

    if (rawItems is! List) {
      throw const FoodAIException('Format hasil AI tidak valid.');
    }

    return FoodAIResult(
      isFoodRelated: json['is_food_related'] == true,
      message: json['message'] as String? ?? '',
      items: rawItems.map((item) {
        if (item is! Map) {
          throw const FoodAIException('Data identifikasi tidak valid.');
        }

        return FoodAIItem.fromJson(Map<String, dynamic>.from(item));
      }).toList(),
    );
  }
}

class FoodAIChatResponse {
  const FoodAIChatResponse({
    required this.isFoodRelated,
    required this.message,
  });

  final bool isFoodRelated;
  final String message;

  factory FoodAIChatResponse.fromJson(Map<String, dynamic> json) {
    final message = json['message'];

    if (message is! String) {
      throw const FoodAIException('Format jawaban AI tidak valid.');
    }

    return FoodAIChatResponse(
      isFoodRelated: json['is_food_related'] == true,
      message: message,
    );
  }
}

class FoodAIService {
  FoodAIService({SupabaseClient? client})
    : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  Future<FoodAIChatResponse> sendMessage({
    required String message,
    List<Map<String, String>> history = const [],
    String? foodContext,
  }) async {
    try {
      final response = await _client.functions.invoke(
        'food-ai',
        body: {
          'action': 'chat',
          'message': message,
          'history': history,
          'foodContext': ?foodContext,
        },
      );

      final data = response.data;

      if (data is! Map) {
        throw const FoodAIException(
          'AI memberikan respons chat yang tidak dikenali.',
        );
      }

      return FoodAIChatResponse.fromJson(Map<String, dynamic>.from(data));
    } on FoodAIException {
      rethrow;
    } on FunctionException catch (error) {
      debugPrint('FoodWise Chat FunctionException');
      debugPrint('Status: ${error.status}');
      debugPrint('Details: ${error.details}');
      debugPrint('Reason: ${error.reasonPhrase}');

      throw FoodAIException(getFoodAIErrorMessage(error));
    } catch (error, stackTrace) {
      debugPrint('FoodWise Chat unexpected error: $error');
      debugPrintStack(stackTrace: stackTrace);

      throw const FoodAIException(
        'Tidak dapat menghubungi layanan AI. Periksa koneksi internet.',
      );
    }
  }

  Future<FoodAIResult> analyzeImage(XFile image) async {
    try {
      final path = image.path.toLowerCase();

      final mimeType = path.endsWith('.png')
          ? 'image/png'
          : path.endsWith('.webp')
          ? 'image/webp'
          : path.endsWith('.jpg') || path.endsWith('.jpeg')
          ? 'image/jpeg'
          : null;

      if (mimeType == null) {
        throw const FoodAIException(
          'Format foto tidak didukung. Gunakan JPG, PNG, atau WEBP.',
        );
      }

      final bytes = await image.readAsBytes();
      final imageBase64 = base64Encode(bytes);

      if (imageBase64.isEmpty || imageBase64.length > 7000000) {
        throw const FoodAIException(
          'Ukuran foto terlalu besar. Silakan pilih foto yang lebih kecil.',
        );
      }

      final response = await _client.functions.invoke(
        'food-ai',
        body: {'imageBase64': imageBase64, 'mimeType': mimeType},
      );

      final data = response.data;

      if (data is! Map) {
        throw const FoodAIException(
          'AI memberikan respons yang tidak dikenali.',
        );
      }

      return FoodAIResult.fromJson(Map<String, dynamic>.from(data));
    } on FoodAIException {
      rethrow;
    } on FunctionException catch (error) {
      debugPrint('FoodWise AI FunctionException');
      debugPrint('Status: ${error.status}');
      debugPrint('Details: ${error.details}');
      debugPrint('Reason: ${error.reasonPhrase}');

      throw FoodAIException(getFoodAIErrorMessage(error));
    } catch (error, stackTrace) {
      debugPrint('FoodWise AI unexpected error: $error');
      debugPrintStack(stackTrace: stackTrace);

      throw const FoodAIException(
        'Tidak dapat menghubungi layanan AI. Periksa koneksi internet.',
      );
    }
  }
}
