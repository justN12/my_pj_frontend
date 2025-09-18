import 'dart:convert';
import 'home_screen.dart';
import 'explore_screen.dart';
import 'settings_screen.dart';
import 'chat_user_detail.dart';
import '../config/api_config.dart';
import 'package:flutter/material.dart';
import '../user_button/user_noti.dart';
import 'package:http/http.dart' as http;
import '../user_button/user_navbar.dart';

class ChatScreen extends StatefulWidget {
  final String userId;
  final String email;

  const ChatScreen({
    super.key,
    required this.userId,
    required this.email,
  });

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  List<Map<String, dynamic>> _chats = [];
  bool _isLoading = true;
  String? _errorMessage;

  String _searchText = '';
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    fetchChats();
  }

  /// เลือกให้เหลือร้านละ 1 แชท (ข้อความล่าสุดสุด)
  List<Map<String, dynamic>> _dedupeByRestaurant(
    List<Map<String, dynamic>> chats,
  ) {
    final Map<String, Map<String, dynamic>> latestByRestaurant = {};

    DateTime _toTime(Map<String, dynamic> m) {
      final s = m['created_at']?.toString();
      return DateTime.tryParse(s ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0);
    }

    for (final c in chats) {
      final r = c['restaurant'] ?? {};
      // รองรับได้ทั้ง restaurant_id และ restaurants_id
      final rid =
          (r['restaurant_id'] ?? r['restaurants_id'] ?? '').toString().trim();
      if (rid.isEmpty) continue;

      if (!latestByRestaurant.containsKey(rid) ||
          _toTime(c).isAfter(_toTime(latestByRestaurant[rid]!))) {
        latestByRestaurant[rid] = c; // เก็บรายการที่เวลาล่าสุด
      }
    }

    // แปลงกลับเป็นลิสต์และเรียงตามเวลาใหม่สุดอยู่บน
    final result = latestByRestaurant.values.toList();
    result.sort((a, b) {
      final ta = _toTime(a);
      final tb = _toTime(b);
      return tb.compareTo(ta);
    });
    return result;
  }

  Future<void> fetchChats() async {
    final url = Uri.parse(
      ApiConfig.baseUrl + ApiConfig.getChatUser + '?user_id=${widget.userId}',
    );
    try {
      final response = await http.get(url, headers: ApiConfig.headers);
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success'] == true) {
          final List<dynamic> rawList = data['data'] ?? [];
          final List<Map<String, dynamic>> mapped = rawList
              .map((e) => Map<String, dynamic>.from(
                  (e as Map).map((k, v) => MapEntry(k.toString(), v))))
              .toList();

          final deduped = _dedupeByRestaurant(mapped);

          setState(() {
            _chats = deduped;
            _isLoading = false;
            _errorMessage = null;
          });
        } else {
          setState(() {
            _isLoading = false;
            _errorMessage = "เกิดข้อผิดพลาดในการดึงข้อมูล";
          });
        }
      } else {
        setState(() {
          _isLoading = false;
          _errorMessage =
              "เกิดข้อผิดพลาดในการเชื่อมต่อ (${response.statusCode})";
        });
      }
    } catch (e) {
      setState(() {
        _isLoading = false;
        _errorMessage = "เกิดข้อผิดพลาดในการเชื่อมต่อ";
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    // ฟิลเตอร์แชทตาม search
    List<Map<String, dynamic>> filteredChats = _chats.where((chat) {
      final restaurant = chat['restaurant'] ?? {};
      final name = (restaurant['restaurants_name'] ?? '').toString();
      if (_searchText.isEmpty) return true;
      return name.contains(_searchText);
    }).toList();

    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        automaticallyImplyLeading: false,
        title: const Padding(
          padding: EdgeInsets.symmetric(horizontal: 8.0),
          child: Text(
            'ข้อความ',
            style: TextStyle(
              color: Colors.black,
              fontSize: 24,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        actions: [
          UserNoti(
            hasNotification: true,
            userId: widget.userId,
          ),
        ],
      ),
      body: Column(
        children: [
          // Search bar
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(28),
                boxShadow: [
                  BoxShadow(
                    color: Colors.grey.withOpacity(0.13),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Row(
                children: [
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 14),
                    child: Icon(Icons.search, color: Colors.grey, size: 26),
                  ),
                  Expanded(
                    child: TextField(
                      controller: _searchController,
                      onChanged: (value) {
                        setState(() {
                          _searchText = value;
                        });
                      },
                      decoration: const InputDecoration(
                        hintText: 'ค้นหาชื่อ ร้านค้า',
                        border: InputBorder.none,
                        isDense: true,
                      ),
                      style:
                          const TextStyle(fontSize: 16, color: Colors.black87),
                    ),
                  ),
                ],
              ),
            ),
          ),
          // Content
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _errorMessage != null
                    ? Center(
                        child: Text(
                          _errorMessage!,
                          style:
                              const TextStyle(color: Colors.red, fontSize: 16),
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        itemCount: filteredChats.length,
                        itemBuilder: (context, index) {
                          final chat = filteredChats[index];
                          return _buildChatItem(chat);
                        },
                      ),
          ),
        ],
      ),
      bottomNavigationBar: UserNavbar(
        userId: widget.userId,
        email: widget.email,
        currentIndex: 2,
      ),
    );
  }

  Widget _buildChatItem(Map<String, dynamic> chat) {
    final restaurant = chat['restaurant'] ?? {};
    final user = chat['user'] ?? {};

    final restaurantId =
        (restaurant['restaurant_id'] ?? restaurant['restaurants_id'] ?? '')
            .toString();

    // รองรับได้ทั้ง message_type และ sender_type
    final sender =
        (chat['message_type'] ?? chat['sender_type'] ?? '').toString().trim();

    String senderPrefix = "";
    if (sender == 'user' && user['user_id']?.toString() == widget.userId) {
      senderPrefix = "คุณ : ";
    } else if (sender == 'restaurant') {
      senderPrefix = "${restaurant['restaurants_name'] ?? ''} : ";
    }

    String sentTime = "";
    final createdAt = chat['created_at']?.toString();
    if (createdAt != null && createdAt.length >= 16) {
      sentTime = "${createdAt.substring(11, 16)} น.";
    }

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 10.0),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.08),
            spreadRadius: 2,
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: () async {
          await Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => ChatUserDetail(
                userId: widget.userId,
                email: widget.email,
                restaurantId: restaurantId,
                restaurantName: restaurant['restaurants_name'] ?? '',
                restaurantImg: restaurant['image_url'] ?? '',
                onMessageSent: fetchChats, // ส่ง callback เพื่อรีเฟรช
              ),
            ),
          );
        },
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              _buildAvatar(ApiConfig.baseUrl + (restaurant['image_url'] ?? '')),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            restaurant['restaurants_name'] ?? '',
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 0.2,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      senderPrefix +
                          (chat['message_text']?.toString() ?? '') +
                          (sentTime.isNotEmpty ? " $sentTime" : ""),
                      style: TextStyle(
                        color: Colors.grey[600],
                        fontSize: 15,
                        height: 1.4,
                        letterSpacing: 0.1,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAvatar(String imageUrl) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.2),
            spreadRadius: 1,
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: CircleAvatar(
        radius: 32,
        backgroundColor: Colors.grey[200],
        backgroundImage: NetworkImage(imageUrl),
        onBackgroundImageError: (_, __) {},
        child: Container(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: Colors.white.withOpacity(0.8),
              width: 2,
            ),
          ),
        ),
      ),
    );
  }
}
