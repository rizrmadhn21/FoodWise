import 'package:flutter_test/flutter_test.dart';
import 'package:foodwise/services/food_ai_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  group('getFoodAIErrorMessage', () {
    test('shows a retry message for backend timeout codes', () {
      const error = FunctionException(
        status: 504,
        details: {'code': 'AI_REQUEST_TIMEOUT'},
      );

      expect(
        getFoodAIErrorMessage(error),
        'AI membutuhkan waktu terlalu lama untuk merespons. Silakan coba lagi.',
      );
    });

    test('shows the daily quota message for Gemini quota errors', () {
      const error = FunctionException(
        status: 429,
        details: {'code': 'DAILY_QUOTA_EXCEEDED'},
      );

      expect(
        getFoodAIErrorMessage(error),
        'Kuota AI hari ini sudah habis. Silakan coba lagi setelah kuota diperbarui.',
      );
    });

    test('preserves useful backend error details', () {
      const error = FunctionException(
        status: 502,
        details: {'error': 'Gemini gagal memproses permintaan.'},
      );

      expect(
        getFoodAIErrorMessage(error),
        'Gemini gagal memproses permintaan.',
      );
    });
  });
}
