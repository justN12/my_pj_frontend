import 'dart:convert';
import 'restaurant_post.dart';
import 'home_restaurants.dart';
import 'settings_restaurants.dart';
import '../config/api_config.dart';
import 'chat_restaurant_detail.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../user_button/restaurant_navbar.dart';

class ChatRestaurantScreen extends StatefulWidget {
  final String restaurantId;
  final String email;

  const ChatRestaurantScreen({
    Key? key,
    required this.restaurantId,
    required this.email,
  }) : super(key: key);

  @override
  State<ChatRestaurantScreen> createState() => _ChatRestaurantScreenState();
}

class _ChatRestaurantScreenState extends State<ChatRestaurantScreen> {
  List<Map<String, dynamic>> _chats = [];
  bool _isLoading = true;
  String? _errorMessage;
  String _searchText = '';
  final TextEditingController _searchController = TextEditingController();

  // เพิ่มตัวกรองประเภทแชท: 0 = ผู้ใช้, 1 = องค์กร
  int _selectedChatType = 0;

  @override
  void initState() {
    super.initState();
    fetchChats();
  }

  // เหลือแชทล่าสุดต่อผู้ใช้แต่ละคน
  List<Map<String, dynamic>> _dedupeByUser(List<Map<String, dynamic>> chats) {
    final Map<String, Map<String, dynamic>> latestByUser = {};

    DateTime _toTime(Map<String, dynamic> m) {
      final s = m['created_at']?.toString();
      return DateTime.tryParse(s ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0);
    }

    for (final c in chats) {
      final user = c['user'] ?? {};
      final uid = (user['user_id'] ?? '').toString().trim();
      if (uid.isEmpty) continue;

      if (!latestByUser.containsKey(uid) ||
          _toTime(c).isAfter(_toTime(latestByUser[uid]!))) {
        latestByUser[uid] = c;
      }
    }

    final result = latestByUser.values.toList();
    result.sort((a, b) => _toTime(b).compareTo(_toTime(a)));
    return result;
  }

  // เพิ่ม dedupe สำหรับองค์กร
  List<Map<String, dynamic>> _dedupeByOrganization(
      List<Map<String, dynamic>> chats) {
    final Map<String, Map<String, dynamic>> latestByOrg = {};
    DateTime _toTime(Map<String, dynamic> m) {
      final s = m['created_at']?.toString();
      return DateTime.tryParse(s ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0);
    }

    for (final c in chats) {
      final org = c['organization'] ?? {};
      final oid = (org['organizations_id'] ?? '').toString().trim();
      if (oid.isEmpty) continue;
      if (!latestByOrg.containsKey(oid) ||
          _toTime(c).isAfter(_toTime(latestByOrg[oid]!))) {
        latestByOrg[oid] = c;
      }
    }
    final result = latestByOrg.values.toList();
    result.sort((a, b) => _toTime(b).compareTo(_toTime(a)));
    return result;
  }

  Future<void> fetchChats() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    String apiPath;
    if (_selectedChatType == 0) {
      // ผู้ใช้
      apiPath = ApiConfig.getChatUser;
    } else {
      // องค์กร
      apiPath = ApiConfig.chatOrganization;
    }

    final url = Uri.parse(
      ApiConfig.baseUrl +
          apiPath +
          (_selectedChatType == 0
              ? '?restaurant_id=${widget.restaurantId}'
              : '?restaurants_id=${widget.restaurantId}'),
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

          List<Map<String, dynamic>> deduped;
          if (_selectedChatType == 0) {
            deduped = _dedupeByUser(mapped);
          } else {
            deduped = _dedupeByOrganization(mapped);
          }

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
    // ปุ่มตัวกรองแบบใหม่
    Widget _buildChatTypeFilter() {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 0),
        child: Row(
          children: [
            Expanded(
              child: GestureDetector(
                onTap: () {
                  if (_selectedChatType != 0) {
                    setState(() {
                      _selectedChatType = 0;
                    });
                    fetchChats();
                  }
                },
                child: Container(
                  height: 40,
                  decoration: BoxDecoration(
                    color: _selectedChatType == 0
                        ? Colors.orange
                        : Colors.grey[200],
                    borderRadius: BorderRadius.circular(12),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    'ผู้ใช้',
                    style: TextStyle(
                      color: _selectedChatType == 0
                          ? Colors.white
                          : Colors.grey[600],
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: GestureDetector(
                onTap: () {
                  if (_selectedChatType != 1) {
                    setState(() {
                      _selectedChatType = 1;
                    });
                    fetchChats();
                  }
                },
                child: Container(
                  height: 40,
                  decoration: BoxDecoration(
                    color: _selectedChatType == 1
                        ? Colors.orange
                        : Colors.grey[200],
                    borderRadius: BorderRadius.circular(12),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    'องค์กร',
                    style: TextStyle(
                      color: _selectedChatType == 1
                          ? Colors.white
                          : Colors.grey[600],
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    // ปรับ filteredChats ให้รองรับทั้งผู้ใช้และองค์กร
    final filteredChats = _chats.where((chat) {
      if (_searchText.isEmpty) return true;
      if (_selectedChatType == 0) {
        // ค้นหาจากชื่อผู้ใช้
        final user = chat['user'] ?? {};
        final userName = (user['user_name'] ?? '').toString();
        final userSurname = (user['user_surname'] ?? '').toString();
        final fullName = (userName + ' ' + userSurname).trim();
        return userName.contains(_searchText) ||
            userSurname.contains(_searchText) ||
            fullName.contains(_searchText);
      } else {
        // ค้นหาจากชื่อองค์กร
        final org = chat['organization'] ?? {};
        final orgName = (org['organizations_name'] ?? '').toString();
        return orgName.contains(_searchText);
      }
    }).toList();

    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        automaticallyImplyLeading: false,
        title: const Text(
          'ข้อความจากลูกค้า',
          style: TextStyle(
            color: Colors.black,
            fontSize: 24,
            fontWeight: FontWeight.bold,
          ),
        ),
        actions: [
          _buildNotificationIcon(),
          const SizedBox(width: 8),
        ],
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
                      decoration: InputDecoration(
                        hintText: _selectedChatType == 0
                            ? 'ค้นหาชื่อผู้ใช้'
                            : 'ค้นหาชื่อองค์กร',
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
          const SizedBox(height: 8),
          _buildChatTypeFilter(), // <-- ย้ายมาตรงนี้ใต้ช่องค้นหา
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
                    : filteredChats.isEmpty
                        ? Center(
                            child: Text(
                              _selectedChatType == 0
                                  ? 'ยังไม่มีข้อความจากลูกค้า'
                                  : 'ยังไม่มีข้อความจากองค์กร',
                              style: TextStyle(
                                  color: Colors.grey[600], fontSize: 16),
                            ),
                          )
                        : ListView.builder(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            itemCount: filteredChats.length,
                            itemBuilder: (context, index) {
                              final chat = filteredChats[index];
                              return _selectedChatType == 0
                                  ? _buildChatItem(chat)
                                  : _buildOrganizationChatItem(chat);
                            },
                          ),
          ),
        ],
      ),
      bottomNavigationBar: RestaurantNavbar(
        restaurantId: widget.restaurantId,
        email: widget.email,
        currentIndex: 2,
      ),
    );
  }

  Widget _buildNotificationIcon() {
    return Stack(
      children: [
        IconButton(
          icon: const Icon(Icons.notifications_none, color: Colors.black),
          onPressed: () {},
        ),
        Positioned(
          right: 8,
          top: 8,
          child: Container(
            padding: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              color: Colors.red,
              borderRadius: BorderRadius.circular(6),
            ),
            constraints: const BoxConstraints(
              minWidth: 14,
              minHeight: 14,
            ),
            child: const Text(
              '3',
              style: TextStyle(
                color: Colors.white,
                fontSize: 8,
                fontWeight: FontWeight.bold,
              ),
              textAlign: TextAlign.center,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildChatItem(Map<String, dynamic> chat) {
    final user = chat['user'] ?? {};
    final userName = user['user_name'] ?? '';
    final userSurname = user['user_surname'] ?? '';
    final fullName =
        userSurname.isNotEmpty ? '$userName $userSurname' : userName;
    final userImg = user['user_img'] ?? '';
    final userId = user['user_id']?.toString() ?? '';
    final messageText = chat['message_text']?.toString() ?? '';
    final createdAt = chat['created_at']?.toString();

    final sender =
        (chat['message_type'] ?? chat['sender_type'] ?? '').toString().trim();

    String senderPrefix = "";
    if (sender == 'restaurant') {
      senderPrefix = "คุณ : ";
    } else if (sender == 'user') {
      senderPrefix = "$fullName : ";
    }

    String sentTime = "";
    if (createdAt != null && createdAt.length >= 16) {
      sentTime = "${createdAt.substring(11, 16)} น.";
    }

    String userImgUrl = userImg.toString();
    if (userImgUrl.isNotEmpty && !userImgUrl.startsWith('http')) {
      userImgUrl = ApiConfig.baseUrl + userImgUrl;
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
              builder: (context) => ChatRestaurantDetail(
                restaurantId: widget.restaurantId,
                email: widget.email,
                userId: userId,
                userName: userName,
                userSurname: userSurname,
                userImg: userImg,
                onMessageSent: fetchChats,
              ),
            ),
          );
        },
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              _buildAvatar(userImgUrl),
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
                            fullName,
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

  Widget _buildOrganizationChatItem(Map<String, dynamic> chat) {
    final org = chat['organization'] ?? {};
    final orgName = org['organizations_name'] ?? '';
    final orgImg = org['image_url'] ?? '';
    final orgId = org['organizations_id']?.toString() ?? '';
    final messageText = chat['message_text']?.toString() ?? '';
    final createdAt = chat['created_at']?.toString();

    final sender =
        (chat['message_type'] ?? chat['sender_type'] ?? '').toString().trim();

    String senderPrefix = "";
    if (sender == 'restaurant') {
      senderPrefix = "คุณ : ";
    } else if (sender == 'organization') {
      senderPrefix = "$orgName : ";
    }

    String sentTime = "";
    if (createdAt != null && createdAt.length >= 16) {
      sentTime = "${createdAt.substring(11, 16)} น.";
    }

    String orgImgUrl = orgImg.toString();
    if (orgImgUrl.isNotEmpty && !orgImgUrl.startsWith('http')) {
      orgImgUrl = ApiConfig.baseUrl + orgImgUrl;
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
              builder: (context) => ChatRestaurantDetail(
                restaurantId: widget.restaurantId,
                email: widget.email,
                userId: orgId,
                userName: orgName,
                userSurname: '',
                userImg: orgImg,
                onMessageSent: fetchChats,
              ),
            ),
          );
        },
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              _buildAvatar(orgImgUrl),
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
                            orgName,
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
            ? Icon(Icons.person, color: Colors.grey[400], size: 32)
            : null,
      ),
    );
  }
}
