import 'dart:convert';
import 'package:http/http.dart' as http;

void main() async {
  // Using Azure API base URL from API_Auth.dart
  const baseUrl =
      'https://skileon-eyajf5bse8g3fudd.northcentralus-01.azurewebsites.net/api';
  const groupId = 1; // Use a real groupId if you know it

  // Fetch messages
  final response = await http.get(
    Uri.parse('$baseUrl/messages?groupId=$groupId'),
  );
  print('Status: \\${response.statusCode}');
  print('Raw body: \\${response.body}');

  try {
    final decoded = json.decode(response.body);
    print('Decoded: \\${json.encode(decoded)}');
    if (decoded is List) {
      for (final msg in decoded) {
        print('MessageText: \\${msg['MessageText'] ?? msg['messageText']}');
      }
    } else if (decoded is Map) {
      final items =
          decoded['data'] ?? decoded['items'] ?? decoded['value'] ?? [];
      for (final msg in items) {
        print('MessageText: \\${msg['MessageText'] ?? msg['messageText']}');
      }
    }
  } catch (e) {
    print('Error decoding response: $e');
  }
}
