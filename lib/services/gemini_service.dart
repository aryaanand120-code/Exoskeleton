import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

class GeminiService {
  GeminiService._();

  static final GeminiService instance = GeminiService._();

  // Academic demo only: replace this value when using a different API key.
// Instead of: const String apiKey = 'AIzaSy...';
  const String apiKey = String.fromEnvironment('GEMINI_API_KEY');

  static const String _model = 'gemini-3.5-flash-lite';
  static const Duration _requestTimeout = Duration(seconds: 60);

  static const String _systemInstruction = '''
You are the health guidance assistant for the Exoskeleton app.

You receive heart rate, SpO2, and body temperature readings.

Reference ranges:
Heart rate: 60-100 BPM
SpO2: 95-100%
Temperature: 36.1-37.2 C

Write ONE clear, natural-language recommendation in 1 to 3 sentences.

Instructions:
- Consider all three readings together.
- Mention the readings that are outside the reference ranges.
- Give practical, relevant wellness advice.
- If all readings are within range, provide a brief reassuring recommendation without claiming the person is completely healthy.
- If a reading is concerning, recommend appropriate rechecking and professional medical advice.
- For severe symptoms such as chest pain, severe breathing difficulty, fainting, or confusion, advise urgent medical attention.
- Do not diagnose diseases or prescribe medication or supplements.
- Do not invent symptoms, medical history, or causes.
- Do not claim that food can cure or normalize a medical condition.
- Do not use headings, bullet points, numbered lists, or labels.
- Return only the recommendation sentence or short paragraph.
- Use simple, friendly English.
- Add a brief medical disclaimer only when appropriate.
''';

  Future<HealthRecommendation> getHealthRecommendation({
    required double heartRate,
    required double spo2,
    required double temperature,
  }) async {
    try {
      if (_apiKey.trim().isEmpty) {
        throw const FormatException(
          'Add your Gemini API key in gemini_service.dart.',
        );
      }

      final endpoint = Uri.https(
        'generativelanguage.googleapis.com',
        '/v1beta/models/$_model:generateContent',
      );

      final prompt =
          '''
Review these current Exoskeleton health readings:

Heart rate: ${heartRate.toStringAsFixed(0)} BPM
SpO2: ${spo2.toStringAsFixed(0)}%
Temperature: ${temperature.toStringAsFixed(1)} C

Reference ranges:
Heart rate: 60-100 BPM
SpO2: 95-100%
Temperature: 36.1-37.2 C

Generate one concise, personalized recommendation in natural sentences.
Consider which readings are low, normal, or high, and provide practical guidance.
Return only the recommendation text, without headings or bullet points.
''';

      final response = await http
          .post(
            endpoint,
            headers: {
              'Content-Type': 'application/json',
              'x-goog-api-key': _apiKey,
            },
            body: jsonEncode({
              'systemInstruction': {
                'parts': [
                  {'text': _systemInstruction},
                ],
              },
              'contents': [
                {
                  'role': 'user',
                  'parts': [
                    {'text': prompt},
                  ],
                },
              ],
              'generationConfig': {'temperature': 0.2},
            }),
          )
          .timeout(_requestTimeout);

      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw HttpException('Gemini API returned HTTP ${response.statusCode}.');
      }

      final Object? decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) {
        throw const FormatException('Gemini API returned invalid JSON.');
      }

      final candidates = decoded['candidates'];
      final recommendation = candidates is List && candidates.isNotEmpty
          ? _textFromCandidate(candidates.first)
          : null;
      if (recommendation == null || recommendation.trim().isEmpty) {
        throw Exception('Gemini returned an empty recommendation.');
      }

      return HealthRecommendation(recommendation: recommendation.trim());
    } on TimeoutException catch (error) {
      throw Exception(
        'Unable to generate AI recommendation: request timed out. $error',
      );
    } catch (error) {
      throw Exception('Unable to generate AI recommendation: $error');
    }
  }

  String? _textFromCandidate(Object? candidate) {
    if (candidate is! Map<String, dynamic>) return null;

    final content = candidate['content'];
    if (content is! Map<String, dynamic>) return null;

    final parts = content['parts'];
    if (parts is! List) return null;

    final textParts = parts
        .whereType<Map<String, dynamic>>()
        .map((part) => part['text'])
        .whereType<String>();

    return textParts.join().trim();
  }
}

class HttpException implements Exception {
  final String message;

  const HttpException(this.message);

  @override
  String toString() => message;
}

class HealthRecommendation {
  final String recommendation;

  const HealthRecommendation({required this.recommendation});

  // Keep these getters so existing Home screen references
  // continue to compile while displaying one sentence.
  String get whatToDo => recommendation;
  String get food => '';
  String get medicalHelp => '';
  String get summary => recommendation;
}
