import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/aura_action.dart';

class AiBrainService {
  Future<AuraAction> askAura({
    required String apiKey,
    required String userMessage,
  }) async {
    if (apiKey.trim().isEmpty) {
      return AuraAction(
        emotion: 'caring',
        replyText:
            'नमस्ते! कृपया Settings में अपनी API Key डालें ताकि मैं पूरा जवाब दे सकूँ। अभी मैंने आपका संदेश सुना: "$userMessage"',
        actionType: 'none',
      );
    }

    final uri = Uri.parse(
      'https://generativelanguage.googleapis.com/v1beta/models/gemini-2.0-flash:generateContent?key=${apiKey.trim()}',
    );

    final prompt = '''
तुम AURA हो — एक समझदार, स्नेही और तेज़ AI असिस्टेंट।
केवल वैध JSON लौटाओ (बिना markdown fence के):
{
  "emotion": "calm | caring | playful | alert",
  "reply_text": "हिंदी में संक्षिप्त और प्राकृतिक जवाब",
  "action": "none | open_home_settings | launch_app | read_notifications",
  "payload": {}
}
उपयोगकर्ता का संदेश: $userMessage
''';

    final response = await http.post(
      uri,
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'contents': [
          {
            'parts': [
              {'text': prompt}
            ]
          }
        ]
      }),
    );

    if (response.statusCode != 200) {
      return AuraAction(
        emotion: 'alert',
        replyText: 'AI सेवा से उत्तर नहीं मिल पाया (कोड ${response.statusCode})।',
        actionType: 'none',
      );
    }

    final decoded = jsonDecode(response.body) as Map<String, dynamic>;
    final candidates = decoded['candidates'] as List<dynamic>?;
    final parts = candidates?.first?['content']?['parts'] as List<dynamic>?;
    final rawText = (parts?.first?['text'] ?? '').toString().trim();
    final cleanJson = rawText
        .replaceAll(RegExp(r'^```json\s*', multiLine: true), '')
        .replaceAll(RegExp(r'^```\s*', multiLine: true), '')
        .replaceAll(RegExp(r'```$', multiLine: true), '')
        .trim();

    try {
      final parsed = jsonDecode(cleanJson) as Map<String, dynamic>;
      return AuraAction.fromJson(parsed);
    } catch (_) {
      return AuraAction(
        emotion: 'calm',
        replyText: rawText.isNotEmpty ? rawText : 'मैं यहाँ हूँ, बताइए कैसे मदद करूँ?',
        actionType: 'none',
      );
    }
  }
}
