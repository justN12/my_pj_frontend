import 'dart:convert';
import '../config/api_config.dart';
import 'package:flutter/material.dart';
import 'chat_organization_detail.dart';
import 'package:http/http.dart' as http;
import '../user_button/organizations_navbar.dart';

class OrganizationChatScreen extends StatefulWidget {
  final String organizationId;
  final String email;
  const OrganizationChatScreen(
      {Key? key, required this.organizationId, required this.email})
      : super(key: key);

  @override
  State<OrganizationChatScreen> createState() => _OrganizationChatScreenState();
}

class _OrganizationChatScreenState extends State<OrganizationChatScreen> {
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

  List<Map<String, dynamic>> _dedupeByRestaurant(
      List<Map<String, dynamic>> chats) {
    final Map<String, Map<String, dynamic>> latestByRestaurant = {};
    DateTime _toTime(Map<String, dynamic> m) {
      final s = m['created_at']?.toString();
      return DateTime.tryParse(s ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0);
    }

    for (final c in chats) {
      final r = c['restaurant'] ?? {};
      final rid =
          (r['restaurant_id'] ?? r['restaurants_id'] ?? '').toString().trim();
      if (rid.isEmpty) continue;
      if (!latestByRestaurant.containsKey(rid) ||
          _toTime(c).isAfter(_toTime(latestByRestaurant[rid]!))) {
        latestByRestaurant[rid] = c;
      }
    }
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
      ApiConfig.baseUrl +
          ApiConfig.chatOrganization +
          '?organizations_id=${widget.organizationId}',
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
      ),
      body: Column(
        children: [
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
                        hintText: 'ค้นหาชื่อ ร้านอาหาร',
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
      bottomNavigationBar: OrganizationsNavbar(
        organizationsId: widget.organizationId,
        email: widget.email,
        currentIndex: 2,
      ),
    );
  }

  Widget _buildChatItem(Map<String, dynamic> chat) {
    final organization = chat['organization'] ?? {};
    final restaurant = chat['restaurant'] ?? {};
    final messageType = chat['message_type']?.toString() ?? '';
    final messageText = chat['message_text']?.toString() ?? '';
    final createdAt = chat['created_at']?.toString();
    String sentTime = "";
    if (createdAt != null && createdAt.length >= 16) {
      sentTime = "${createdAt.substring(11, 16)} น.";
    }
    String senderPrefix = "";
    if (messageType == 'organization' &&
        organization['organizations_id']?.toString() == widget.organizationId) {
      senderPrefix = "คุณ : ";
    } else if (messageType == 'restaurant') {
      senderPrefix = (restaurant['restaurants_name'] ?? '') + ' : ';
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
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => ChatOrganizationDetail(
                organizationId:
                    organization['organizations_id']?.toString() ?? '',
                email: widget.email,
                restaurantId: restaurant['restaurants_id']?.toString() ?? '',
                restaurantName: restaurant['restaurants_name'] ?? '',
                restaurantImg: restaurant['image_url'] ?? '',
                organizationName: organization['organizations_name'] ?? '',
                organizationImg: organization['image_url'] ?? '',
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
                          messageText +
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
        backgroundImage: imageUrl.isNotEmpty ? NetworkImage(imageUrl) : null,
        onBackgroundImageError: (_, __) {},
        child: imageUrl.isEmpty
            ? Icon(Icons.store, color: Colors.grey, size: 32)
            : null,
      ),
    );
  }
}
