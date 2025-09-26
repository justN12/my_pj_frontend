import 'dart:convert';
import '../config/api_config.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

class ChatRestaurantDetail extends StatefulWidget {
  final String restaurantId;
  final String email;
  final String userId;
  final String userName;
  final String userSurname;
  final String userImg;
  final VoidCallback? onMessageSent;

  const ChatRestaurantDetail({
    Key? key,
    required this.restaurantId,
    required this.email,
    required this.userId,
    required this.userName,
    required this.userSurname,
    required this.userImg,
    this.onMessageSent,
  }) : super(key: key);

  @override
  State<ChatRestaurantDetail> createState() => _ChatRestaurantDetailState();
}

class _ChatRestaurantDetailState extends State<ChatRestaurantDetail> {
  List<Map<String, dynamic>> _messages = [];
  bool _isLoading = true;
  String? _errorMessage;
  final TextEditingController _messageController = TextEditingController();

  @override
  void initState() {
    super.initState();
    fetchMessages();
  }

  Future<void> fetchMessages() async {
    String apiPath;
    String idParam;
    if (widget.userSurname.isEmpty) {
      // องค์กร
      apiPath = ApiConfig.chatOrganization;
      idParam = 'organizations_id';
    } else {
      // ผู้ใช้
      apiPath = ApiConfig.getChatUser;
      idParam = 'user_id';
    }
    final url = Uri.parse(ApiConfig.baseUrl +
        apiPath +
        '?restaurant_id=${widget.restaurantId}&$idParam=${widget.userId}');
    try {
      final response = await http.get(url, headers: ApiConfig.headers);
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success'] == true) {
          final List<dynamic> rawList = data['data'];
          setState(() {
            _messages = rawList
                .map(
                    (e) => Map<String, dynamic>.from(e as Map<String, dynamic>))
                .toList()
                .reversed
                .toList();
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

  Future<void> sendMessage() async {
    final text = _messageController.text.trim();
    if (text.isEmpty) return;

    String apiPath;
    Map<String, dynamic> bodyMap;
    if (widget.userSurname.isEmpty) {
      // ร้านอาหารส่งข้อความไปหาองค์กร
      apiPath = ApiConfig.chatOrganization;
      bodyMap = {
        "message_text": text,
        "organizations_id": int.tryParse(widget.userId) ?? widget.userId,
        "restaurants_id":
            int.tryParse(widget.restaurantId) ?? widget.restaurantId,
        "message_type": "restaurant"
      };
    } else {
      // ผู้ใช้
      apiPath = ApiConfig.getChatUser;
      bodyMap = {
        "message_text": text,
        "user_id": int.tryParse(widget.userId) ?? widget.userId,
        "restaurants_id":
            int.tryParse(widget.restaurantId) ?? widget.restaurantId,
        "message_type": "restaurant"
      };
    }

    final url = Uri.parse(ApiConfig.baseUrl + apiPath);

    try {
      final response = await http.post(
        url,
        headers: {...ApiConfig.headers, "Content-Type": "application/json"},
        body: json.encode(bodyMap),
      );
      if (response.statusCode == 201) {
        _messageController.clear();
        final data = json.decode(response.body);
        if (data['success'] == true && data['data'] != null) {
          setState(() {
            _messages.add(Map<String, dynamic>.from(data['data']));
          });
        }
        await fetchMessages();
        if (widget.onMessageSent != null) {
          widget.onMessageSent!();
        }
      }
    } catch (e) {
      // handle error if needed
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final fullName = widget.userSurname.isNotEmpty
        ? '${widget.userName} ${widget.userSurname}'
        : widget.userName;
    String userImgUrl = widget.userImg;
    if (userImgUrl.isNotEmpty && !userImgUrl.startsWith('http')) {
      userImgUrl = ApiConfig.baseUrl + userImgUrl;
    }

    return Scaffold(
      backgroundColor: Colors.grey[50],
      resizeToAvoidBottomInset: true,
      appBar: AppBar(
        backgroundColor: Colors.orange,
        elevation: 0,
        title: Row(
          children: [
            CircleAvatar(
              backgroundImage:
                  userImgUrl.isNotEmpty ? NetworkImage(userImgUrl) : null,
              backgroundColor: Colors.grey[300],
              child: userImgUrl.isEmpty
                  ? Icon(Icons.person, color: Colors.white, size: 18)
                  : null,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                fullName,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 18,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _errorMessage != null
              ? Center(
                  child: Text(_errorMessage!,
                      style: const TextStyle(color: Colors.red, fontSize: 16)))
              : ListView.builder(
                  padding:
                      const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
                  itemCount: _messages.length,
                  itemBuilder: (context, index) {
                    final msg = _messages[index];
                    final isRestaurant = msg['message_type'] == 'restaurant';
                    final isUser = msg['message_type'] == 'user';
                    final isOrganization = msg['message_type'] ==
                            'organization' &&
                        msg['organization']?['organizations_id']?.toString() ==
                            widget.userId;
                    final time = msg['created_at'] != null &&
                            msg['created_at'].length >= 16
                        ? msg['created_at'].substring(11, 16) + " น."
                        : "";

                    // avatar สำหรับผู้ใช้
                    String userImgUrl = '';
                    if (msg['user']?['user_img'] != null) {
                      userImgUrl = msg['user']['user_img'].toString();
                      if (userImgUrl.isNotEmpty &&
                          !userImgUrl.startsWith('http')) {
                        userImgUrl = ApiConfig.baseUrl + userImgUrl;
                      }
                    }

                    Widget avatarWidget = SizedBox.shrink();
                    if (isUser) {
                      avatarWidget = Padding(
                        padding: const EdgeInsets.only(right: 8, top: 12),
                        child: CircleAvatar(
                          radius: 16,
                          backgroundImage: userImgUrl.isNotEmpty
                              ? NetworkImage(userImgUrl)
                              : null,
                          backgroundColor: Colors.grey[300],
                          child: userImgUrl.isEmpty
                              ? Icon(Icons.person,
                                  color: Colors.white, size: 18)
                              : null,
                        ),
                      );
                    }
                    // avatar สำหรับองค์กร
                    String orgImgUrl = '';
                    if (msg['organization']?['image_url'] != null) {
                      orgImgUrl = msg['organization']['image_url'].toString();
                      if (orgImgUrl.isNotEmpty &&
                          !orgImgUrl.startsWith('http')) {
                        orgImgUrl = ApiConfig.baseUrl + orgImgUrl;
                      }
                    }

                    if (isOrganization) {
                      avatarWidget = Padding(
                        padding: const EdgeInsets.only(right: 8, top: 12),
                        child: CircleAvatar(
                          radius: 16,
                          backgroundImage: orgImgUrl.isNotEmpty
                              ? NetworkImage(orgImgUrl)
                              : null,
                          backgroundColor: Colors.grey[300],
                          child: orgImgUrl.isEmpty
                              ? Icon(Icons.business,
                                  color: Colors.white, size: 18)
                              : null,
                        ),
                      );
                    }

                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Align(
                            alignment: isRestaurant
                                ? Alignment.centerRight
                                : Alignment.centerLeft,
                            child: Row(
                              mainAxisAlignment: isRestaurant
                                  ? MainAxisAlignment.end
                                  : MainAxisAlignment.start,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (isUser) avatarWidget,
                                if (isOrganization)
                                  avatarWidget, // สำหรับองค์กร (เดิม)
                                Flexible(
                                  child: isRestaurant
                                      // ข้อความฝั่งร้านอาหาร (ชิดขวา + เวลาอยู่ซ้ายกล่องข้อความ)
                                      ? Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.end,
                                          crossAxisAlignment:
                                              CrossAxisAlignment.end,
                                          children: [
                                            Padding(
                                              padding: const EdgeInsets.only(
                                                  right: 8, bottom: 2),
                                              child: Text(
                                                time,
                                                style: const TextStyle(
                                                    color: Colors.grey,
                                                    fontSize: 13),
                                              ),
                                            ),
                                            Container(
                                              margin: const EdgeInsets.only(
                                                  top: 0, bottom: 2, left: 0),
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      horizontal: 14,
                                                      vertical: 10),
                                              decoration: BoxDecoration(
                                                color: Colors.orange,
                                                borderRadius:
                                                    BorderRadius.circular(18),
                                                boxShadow: [
                                                  BoxShadow(
                                                      color: Colors.grey
                                                          .withOpacity(0.08),
                                                      blurRadius: 6)
                                                ],
                                              ),
                                              child: Text(
                                                msg['message_text'] ?? '',
                                                style: const TextStyle(
                                                  color: Colors.white,
                                                  fontSize: 16,
                                                ),
                                              ),
                                            ),
                                          ],
                                        )
                                      // ข้อความฝั่งองค์กร (avatar + ข้อความ + เวลา)
                                      : Row(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.end,
                                          children: [
                                            Container(
                                              margin: const EdgeInsets.only(
                                                  top: 2, bottom: 2),
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      horizontal: 14,
                                                      vertical: 10),
                                              decoration: BoxDecoration(
                                                color: Colors.white,
                                                borderRadius:
                                                    BorderRadius.circular(18),
                                                boxShadow: [
                                                  BoxShadow(
                                                      color: Colors.grey
                                                          .withOpacity(0.08),
                                                      blurRadius: 6)
                                                ],
                                              ),
                                              child: Text(
                                                msg['message_text'] ?? '',
                                                style: const TextStyle(
                                                  color: Colors.black,
                                                  fontSize: 16,
                                                ),
                                              ),
                                            ),
                                            Padding(
                                              padding: const EdgeInsets.only(
                                                  left: 8, bottom: 2),
                                              child: Text(
                                                time,
                                                style: const TextStyle(
                                                    color: Colors.grey,
                                                    fontSize: 13),
                                              ),
                                            ),
                                          ],
                                        ),
                                ),
                                if (isRestaurant) const SizedBox(width: 0),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
      bottomNavigationBar: AnimatedPadding(
        duration: const Duration(milliseconds: 150),
        padding: EdgeInsets.only(bottom: bottomInset),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Row(
              children: [
                Expanded(
                  child: Container(
                    height: 48,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: Colors.grey.shade400),
                    ),
                    alignment: Alignment.center,
                    child: TextField(
                      controller: _messageController,
                      decoration: const InputDecoration(
                        hintText: 'ข้อความ',
                        border: InputBorder.none,
                        contentPadding:
                            EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                      ),
                      style: const TextStyle(fontSize: 16),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                IconButton(
                  icon: const Icon(Icons.send, size: 28, color: Colors.black),
                  onPressed: () {
                    sendMessage();
                  },
                  splashRadius: 24,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
