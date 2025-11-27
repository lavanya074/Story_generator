import 'dart:convert';
import 'package:flutter/services.dart';

class EnvData {
  static String apiKey = "";

  static Future<void> load() async {
    final jsonString = await rootBundle.loadString('.env/env.json');
    final data = jsonDecode(jsonString);
    apiKey = data['API_KEY'] ?? "";
  }
}
