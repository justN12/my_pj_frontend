import 'dart:convert';
import '../config/api_config.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

class ChatOrganizationDetail extends StatefulWidget {
  final String organizationId;
  final String email;
  final String restaurantId;
  final String restaurantName;
  final String restaurantImg;
  final String organizationName;
  final String organizationImg;
  final VoidCallback? onMessageSent;

  const ChatOrganizationDetail({
    Key? key,
    required this.organizationId,
    required this.email,
    required this.restaurantId,
    required this.restaurantName,
    required this.restaurantImg,
    required this.organizationName,
    required this.organizationImg,
    this.onMessageSent,
  }) : super(key: key);

  @override
  State<ChatOrganizationDetail> createState() => _ChatOrganizationDetailState();
}

class _ChatOrganizationDetailState extends State<ChatOrganizationDetail> {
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
    final url = Uri.parse(ApiConfig.baseUrl +
        ApiConfig.chatOrganization +
        '?organizations_id=${widget.organizationId}&restaurants_id=${widget.restaurantId}');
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
                .toList(); // reverse เพื่อให้ข้อความใหม่อยู่ล่างสุด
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
    final url = Uri.parse(ApiConfig.baseUrl + ApiConfig.chatOrganization);
    final body = json.encode({
      "message_text": text,
      "organizations_id":
          int.tryParse(widget.organizationId) ?? widget.organizationId,
      "restaurants_id":
          int.tryParse(widget.restaurantId) ?? widget.restaurantId,
      "message_type": "organization"
    });
    try {
      final response = await http.post(
        url,
        headers: {...ApiConfig.headers, "Content-Type": "application/json"},
        body: body,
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
    } catch (e) {}
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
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
                  NetworkImage(ApiConfig.baseUrl + widget.restaurantImg),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                widget.restaurantName,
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
                    final isOrganization = msg['message_type'] ==
                            'organization' &&
                        msg['organization']['organizations_id']?.toString() ==
                            widget.organizationId;
                    final isRestaurant = msg['message_type'] == 'restaurant';
                    final time = msg['created_at'] != null &&
                            msg['created_at'].length >= 16
                        ? msg['created_at'].substring(11, 16) + " น."
                        : "";
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Align(
                            alignment: isOrganization
                                ? Alignment.centerRight
                                : Alignment.centerLeft,
                            child: Row(
                              mainAxisAlignment: isOrganization
                                  ? MainAxisAlignment.end
                                  : MainAxisAlignment.start,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Flexible(
                                  child: isOrganization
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
                                      : Row(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.end,
                                          children: [
                                            Padding(
                                              padding: const EdgeInsets.only(
                                                  right: 8, bottom: 2),
                                              child: CircleAvatar(
                                                radius: 16,
                                                backgroundImage: (msg[
                                                                'restaurant'] !=
                                                            null &&
                                                        msg['restaurant']
                                                                ['image_url'] !=
                                                            null &&
                                                        msg['restaurant']
                                                                ['image_url']
                                                            .toString()
                                                            .isNotEmpty)
                                                    ? NetworkImage(
                                                        ApiConfig.baseUrl +
                                                            msg['restaurant']
                                                                ['image_url'])
                                                    : null,
                                                backgroundColor:
                                                    Colors.grey[300],
                                                child: (msg['restaurant'] ==
                                                            null ||
                                                        msg['restaurant']
                                                                ['image_url'] ==
                                                            null ||
                                                        msg['restaurant']
                                                                ['image_url']
                                                            .toString()
                                                            .isEmpty)
                                                    ? Icon(Icons.store,
                                                        color: Colors.white,
                                                        size: 18)
                                                    : null,
                                              ),
                                            ),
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
                                if (isOrganization) const SizedBox(width: 0),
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
