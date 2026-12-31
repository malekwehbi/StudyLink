import 'dart:convert';

import 'package:http/http.dart' as http;

class ApiService {
  static const String baseUrl =
      'https://studylink-malekwehbi12.wasmer.app/backend';

  static Future<Map<String, dynamic>> get(
    String endpoint, {
    String? token,
  }) async {
    final response = await http
        .get(
          Uri.parse('$baseUrl/$endpoint'),
          headers: {
            'Accept': 'application/json',
            if (token != null) 'Authorization': 'Bearer $token',
          },
        )
        .timeout(const Duration(seconds: 30));

    return parseResponse(response);
  }

  static Future<Map<String, dynamic>> post(
    String endpoint,
    Map<String, dynamic> data, {
    String? token,
  }) async {
    final response = await http
        .post(
          Uri.parse('$baseUrl/$endpoint'),
          headers: {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
            if (token != null) 'Authorization': 'Bearer $token',
          },
          body: jsonEncode(data),
        )
        .timeout(const Duration(seconds: 30));

    return parseResponse(response);
  }

  static Map<String, dynamic> parseResponse(http.Response response) {
    try {
      final result = jsonDecode(response.body);

      if (result is Map<String, dynamic>) {
        return result;
      }

      return {'success': false, 'message': 'Invalid server response.'};
    } catch (e) {
      return {
        'success': false,
        'message': 'Server error: ${response.statusCode}',
      };
    }
  }
}
