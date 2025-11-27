import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:logger/logger.dart';
import 'package:story_generator/models/failure.dart';
import 'package:story_generator/models/item_data.dart';
import 'package:story_generator/services/ai_service/i_ai_service.dart';
import 'package:story_generator/ui/shared/constants/env_data.dart';

import '../../models/story_params.dart';

class AIService extends IAIService {
  final _log = Logger();

  /// YOUR MODELS (based on your Cloud model list)
  static const String visionModel = "gemini-2.5-flash"; 
  static const String textModel = "gemini-2.5-pro";

  @override
  Future<List<String>> getItemsFromImage(File image) async {
    try {
      final bytes = await image.readAsBytes();

      final uri = Uri.parse(
          "https://generativelanguage.googleapis.com/v1/models/$visionModel:generateContent?key=${EnvData.apiKey}");

      final body = {
        "contents": [
          {
            "parts": [
              {
                "text":
                    "Analyze this image and return ONLY a valid JSON array in this exact format:\n"
                    "[{\"name\":\"object name\", \"description\":\"short description\"}]\n"
                    "Do NOT add any text before or after the JSON. Only JSON."
              },
              {
                "inlineData": {
                  "mimeType": "image/png",
                  "data": base64Encode(bytes)
                }
              }
            ]
          }
        ]
      };

      final response = await http.post(
        uri,
        headers: {"Content-Type": "application/json"},
        body: jsonEncode(body),
      );

      final decoded = jsonDecode(response.body);

      if (decoded["error"] != null) {
        throw Failure(message: decoded["error"]["message"]);
      }

      final rawText =
          decoded["candidates"][0]["content"]["parts"][0]["text"]?.trim() ??
              "";

      if (rawText.isEmpty) {
        throw Failure(
            message: "Model returned empty response. Try another image.");
      }

      // Try parsing JSON safely
      List<dynamic> parsed;
      try {
        parsed = jsonDecode(rawText);
      } catch (e) {
        print("⚠ RAW RESPONSE FROM GEMINI (NOT JSON):");
        print(rawText);
        throw Failure(
          message:
              "Model did not return valid JSON. Try again or use a clearer image.",
          data: e,
        );
      }

      final items = parsed.map((e) => ItemData.fromMap(e)).toList();

      return items.map((e) => e.value).toList();
    } catch (e, s) {
      _log.e(e, stackTrace: s);
      throw Failure(
        message: "Failed to identify objects: $e",
        data: e,
      );
    }
  }

  @override
  Future<String> fetchStoryDetail(StoryParams storyParams) async {
    try {
      final prompt =
          "Create a bedtime story using these items: ${storyParams.items}. "
          "Genre: ${storyParams.genre}. "
          "Length: ${storyParams.parsedLength}. "
          "Language: ${storyParams.language}. "
          "Make it emotional, smooth, engaging, and culturally accurate.";

      final uri = Uri.parse(
          "https://generativelanguage.googleapis.com/v1/models/$textModel:generateContent?key=${EnvData.apiKey}");

      final body = {
        "contents": [
          {
            "parts": [
              {"text": prompt}
            ]
          }
        ]
      };

      final response = await http.post(
        uri,
        headers: {"Content-Type": "application/json"},
        body: jsonEncode(body),
      );

      final decoded = jsonDecode(response.body);

      if (decoded["error"] != null) {
        throw Failure(message: decoded["error"]["message"]);
      }

      final story =
          decoded["candidates"][0]["content"]["parts"][0]["text"]?.trim() ??
              "No story generated.";

      return story;
    } catch (e, s) {
      _log.e(e, stackTrace: s);
      throw Failure(
        message: "Failed to generate story: $e",
        data: e,
      );
    }
  }

  @override
  Stream<String> streamStoryDetail(StoryParams storyParams) {
    return const Stream.empty();
  }
}
