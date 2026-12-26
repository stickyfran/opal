import 'i18n.dart';
import 'dart:convert';
import 'dart:io';
import '../models/exported_config.dart';

enum PolishStyle {
  smart('sparkles'),
  professional('book-2'),
  casual('bulb'),
  summarize('list');

  final String icon;
  const PolishStyle(this.icon);

  String get label => switch (this) {
        PolishStyle.smart => tr('Pulido IA', 'Polish'),
        PolishStyle.professional => tr('Profesional', 'Professional'),
        PolishStyle.casual => tr('Natural', 'Casual'),
        PolishStyle.summarize => tr('Resumir', 'Summarize'),
      };

  String get description => switch (this) {
        PolishStyle.smart => tr('Mejora gramática y fluidez manteniendo Markdown', 'Fix grammar & flow while preserving Markdown'),
        PolishStyle.professional => tr('Tono riguroso, claro y objetivo', 'Formal, precise, objective tone'),
        PolishStyle.casual => tr('Tono cercano, claro y expresivo', 'Friendly, clear, expressive tone'),
        PolishStyle.summarize => tr('Extrae ideas clave y tareas', 'Extract key points and action items'),
      };
}

class AiService {
  static String getSystemPrompt(PolishStyle style) {
    switch (style) {
      case PolishStyle.smart:
        return tr('Eres un editor profesional. Mejora gramática, ortografía y fluidez manteniendo el formato Markdown y bloques de código. Responde solo con el texto pulido.', 'You are a professional editor. Fix grammar, spelling, and flow while preserving Markdown formatting and code blocks. Output only the polished text.');
      case PolishStyle.professional:
        return tr('Eres un editor académico y técnico. Reescribe el texto con tono formal, claro y objetivo manteniendo Markdown. Responde solo con el texto reescrito.', 'You are an academic and technical editor. Rewrite the text formally, clearly, and objectively while preserving Markdown. Output only the rewritten text.');
      case PolishStyle.casual:
        return tr('Eres un redactor claro y cercano. Reescribe el texto en un tono natural y fácil de entender manteniendo Markdown. Responde solo con el texto.', 'You are a friendly writer. Rewrite the text in a natural, easy-to-read tone while preserving Markdown. Output only the rewritten text.');
      case PolishStyle.summarize:
        return tr('Eres un asistente de síntesis. Resume las ideas clave y tareas en una lista Markdown clara y concisa. Responde solo con el resumen.', 'You are a concise summarizer. Extract key points and action items as a clear Markdown list. Output only the summary.');
    }
  }

  static Future<String> execute({
    required String text,
    required PolishStyle style,
    required ExportedAiProvider provider,
    HttpClient? client,
  }) async {
    final sysPrompt = getSystemPrompt(style);
    final baseUrl = provider.baseUrl.trim().replaceAll(RegExp(r'/+$'), '');
    final isAnthropic = provider.kind.toLowerCase() == 'anthropic';

    final uri = isAnthropic
        ? Uri.parse('$baseUrl/v1/messages')
        : (baseUrl.endsWith('/v1')
            ? Uri.parse('$baseUrl/chat/completions')
            : Uri.parse('$baseUrl/v1/chat/completions'));

    final ioClient = client ?? HttpClient();
    try {
      final request = await ioClient.postUrl(uri);
      request.headers.set('content-type', 'application/json; charset=utf-8');

      if (isAnthropic) {
        request.headers.set('x-api-key', provider.apiKey);
        request.headers.set('anthropic-version', '2023-06-01');
        final payload = jsonEncode({
          'model': provider.chatModel,
          'max_tokens': 4096,
          'system': sysPrompt,
          'messages': [
            {'role': 'user', 'content': text}
          ],
        });
        request.write(payload);
      } else {
        request.headers.set('Authorization', 'Bearer ${provider.apiKey}');
        final payload = jsonEncode({
          'model': provider.chatModel,
          'messages': [
            {'role': 'system', 'content': sysPrompt},
            {'role': 'user', 'content': text}
          ],
          'temperature': 0.3,
        });
        request.write(payload);
      }

      final response = await request.close();
      final respBody = await response.transform(utf8.decoder).join();

      if (response.statusCode != 200) {
        throw Exception(tr('Error del servicio IA (${response.statusCode}): $respBody', 'AI service error (${response.statusCode}): $respBody'));
      }

      final json = jsonDecode(respBody) as Map<String, dynamic>;
      if (isAnthropic) {
        final content = json['content'] as List<dynamic>?;
        if (content != null && content.isNotEmpty) {
          final textBlocks = content
              .whereType<Map<String, dynamic>>()
              .where((b) => b['type'] == 'text')
              .map((b) => b['text'] as String? ?? '')
              .join('\n');
          if (textBlocks.isNotEmpty) return textBlocks.trim();
        }
      } else {
        final choices = json['choices'] as List<dynamic>?;
        if (choices != null && choices.isNotEmpty) {
          final first = choices.first as Map<String, dynamic>;
          final msg = first['message'] as Map<String, dynamic>?;
          return (msg?['content'] as String? ?? '').trim();
        }
      }
      throw Exception(tr('La IA no devolvió contenido válido', 'AI returned no valid content'));
    } finally {
      if (client == null) {
        ioClient.close();
      }
    }
  }

  static Future<Map<String, dynamic>> testConnection({
    required ExportedAiProvider provider,
    String? customModel,
    HttpClient? client,
  }) async {
    final baseUrl = provider.baseUrl.trim().replaceAll(RegExp(r'/+$'), '');
    final isAnthropic = provider.kind.toLowerCase() == 'anthropic';
    final targetModel = (customModel != null && customModel.trim().isNotEmpty)
        ? customModel.trim()
        : provider.chatModel;

    final uri = isAnthropic
        ? Uri.parse('$baseUrl/v1/messages')
        : (baseUrl.endsWith('/v1')
            ? Uri.parse('$baseUrl/chat/completions')
            : Uri.parse('$baseUrl/v1/chat/completions'));

    final ioClient = client ?? HttpClient();
    final stopwatch = Stopwatch()..start();
    try {
      final request = await ioClient.postUrl(uri);
      request.headers.set('content-type', 'application/json; charset=utf-8');

      if (isAnthropic) {
        request.headers.set('x-api-key', provider.apiKey);
        request.headers.set('anthropic-version', '2023-06-01');
        final payload = jsonEncode({
          'model': targetModel,
          'max_tokens': 16,
          'messages': [
            {'role': 'user', 'content': 'ping'}
          ],
        });
        request.write(payload);
      } else {
        request.headers.set('Authorization', 'Bearer ${provider.apiKey}');
        final payload = jsonEncode({
          'model': targetModel,
          'max_tokens': 16,
          'messages': [
            {'role': 'user', 'content': 'ping'}
          ],
        });
        request.write(payload);
      }

      final response = await request.close();
      final respBody = await response.transform(utf8.decoder).join();
      stopwatch.stop();

      if (response.statusCode != 200) {
        throw Exception('HTTP ${response.statusCode}: $respBody');
      }

      return {
        'success': true,
        'latency_ms': stopwatch.elapsedMilliseconds,
        'model': targetModel,
      };
    } finally {
      if (client == null) {
        ioClient.close();
      }
    }
  }
}
