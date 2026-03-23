import 'dart:convert';
import 'package:http/http.dart' as http;

void main() async {
  const baseUrl =
      'https://skileon-eyajf5bse8g3fudd.northcentralus-01.azurewebsites.net/api';
  const groupId = 40; // Test with group 40

  print('=== Testing /groupmessages/group/{groupId} endpoint ===');
  print('Endpoint: $baseUrl/groupmessages/group/$groupId\n');

  try {
    final response = await http.get(
      Uri.parse('$baseUrl/groupmessages/group/$groupId'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer token_here', // Add your token if needed
      },
    );

    print('Status Code: ${response.statusCode}');
    print('Response Length: ${response.body.length} bytes\n');

    final decoded = json.decode(response.body);

    if (decoded is List) {
      print('Response Type: List with ${decoded.length} items\n');

      // Show first 3 messages in detail
      for (int i = 0; i < (decoded.length > 3 ? 3 : decoded.length); i++) {
        print('Message $i:');
        print(json.encode(decoded[i]));
        print('');
      }

      // Check for duplicates and groupIds
      Map<int, int> messageIdCount = {};
      Set<int> groupIds = {};

      for (var msg in decoded) {
        var msgId = msg['messageId'] ?? msg['MessageID'] ?? 0;
        var grpId =
            msg['GroupId'] ??
            msg['GroupID'] ??
            msg['groupId'] ??
            msg['group_id'] ??
            0;

        messageIdCount[msgId] = (messageIdCount[msgId] ?? 0) + 1;
        groupIds.add(grpId);
      }

      print('\n=== Analysis ===');
      print('Total messages: ${decoded.length}');
      print('Unique GroupIds in response: $groupIds');

      // Check for duplicates
      var duplicates =
          messageIdCount.entries.where((e) => e.value > 1).toList();
      if (duplicates.isNotEmpty) {
        print('\n⚠️  DUPLICATE MESSAGE IDS FOUND:');
        for (var dup in duplicates) {
          print('  MessageID ${dup.key}: appears ${dup.value} times');
        }
      } else {
        print('✓ No duplicate MessageIds');
      }
    } else if (decoded is Map) {
      print('Response Type: Map/Object');
      print(json.encode(decoded));
    }
  } catch (e) {
    print('Error: $e');
  }
}
