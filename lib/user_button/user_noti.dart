import 'dart:convert';
import '../screens/noti.dart';
import '../screens/basket.dart';
import '../config/api_config.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

class UserNoti extends StatefulWidget {
  final bool hasNotification;
  final String userId;

  const UserNoti({
    Key? key,
    required this.hasNotification,
    required this.userId,
  }) : super(key: key);

  @override
  UserNotiState createState() => UserNotiState();

  // Static for global refresh
  static String? _lastUserId;
  static UserNotiState? _lastState;

  static Future<void> refreshCartCountForUser(String userId) async {
    if (_lastUserId == userId && _lastState != null) {
      await _lastState!.refreshCartCount();
    }
  }

  // เพิ่ม getter สำหรับจำนวนในตะกร้า
  static int get cartCount => _lastState?.cartCount ?? 0;
}

class UserNotiState extends State<UserNoti> {
  int _cartCount = 0;

  int get cartCount => _cartCount; // <-- เพิ่ม getter นี้

  @override
  void initState() {
    super.initState();
    // Save last state for global access
    UserNoti._lastUserId = widget.userId;
    UserNoti._lastState = this;
    refreshCartCount();
  }

  Future<void> refreshCartCount() async {
    try {
      final response = await http.post(
        Uri.parse(ApiConfig.baseUrl + ApiConfig.basket),
        headers: ApiConfig.headers,
        body: '{"user_id":"${widget.userId}"}',
      );
      if (response.statusCode == 200) {
        final decoded =
            response.body.isNotEmpty ? response.body : '{"data":[]}';
        final parsed = json.decode(decoded);
        final List<dynamic>? dataList =
            parsed is Map && parsed.containsKey('data')
                ? parsed['data'] as List<dynamic>
                : null;
        int totalFoodQuantity = 0;
        if (dataList != null) {
          for (final item in dataList) {
            final qty =
                int.tryParse(item['food_quantity']?.toString() ?? '0') ?? 0;
            totalFoodQuantity += qty;
          }
        }
        if (mounted) {
          setState(() {
            _cartCount = totalFoodQuantity;
          });
        }
      }
    } catch (_) {
      // ignore error, cartCount = 0
    }
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        // ตะกร้า
        Container(
          margin: const EdgeInsets.symmetric(horizontal: 2),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            boxShadow: [
              BoxShadow(
                color: Colors.orange.withOpacity(0.12),
                blurRadius: 5,
                offset: const Offset(0, 1),
              ),
            ],
            border: Border.all(
              color: Colors.orange.withOpacity(0.12),
              width: 1,
            ),
          ),
          child: Stack(
            children: [
              IconButton(
                icon: const Icon(Icons.shopping_bag_outlined,
                    color: Color(0xFFFF6B6B), size: 22),
                padding: const EdgeInsets.all(6),
                constraints: const BoxConstraints(),
                onPressed: () async {
                  // รอผลลัพธ์จาก BasketScreen แล้ว refresh
                  await Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => BasketScreen(
                        userId: widget.userId,
                        // เพิ่ม callback สำหรับ refresh
                        onCartChanged: refreshCartCount,
                      ),
                    ),
                  );
                  refreshCartCount();
                },
              ),
              if (_cartCount > 0)
                Positioned(
                  right: 2,
                  top: 2,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 3, vertical: 1),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [Colors.red, Colors.orange.shade400],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(6),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.red.withOpacity(0.3),
                          blurRadius: 2,
                          offset: const Offset(0, 1),
                        ),
                      ],
                      border: Border.all(color: Colors.white, width: 1),
                    ),
                    child: Text(
                      _cartCount.toString(),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 8,
                        fontWeight: FontWeight.bold,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
            ],
          ),
        ),
        // แจ้งเตือน
        Container(
          margin: const EdgeInsets.symmetric(horizontal: 2),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            boxShadow: [
              BoxShadow(
                color: Colors.green.withOpacity(0.10),
                blurRadius: 5,
                offset: const Offset(0, 1),
              ),
            ],
            border: Border.all(
              color: Colors.green.withOpacity(0.10),
              width: 1,
            ),
          ),
          child: Stack(
            children: [
              IconButton(
                icon: const Icon(Icons.notifications_none,
                    color: Color(0xFF10B981), size: 22),
                padding: const EdgeInsets.all(6),
                constraints: const BoxConstraints(),
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (context) => const NotiScreen()),
                  );
                },
              ),
              if (widget.hasNotification)
                Positioned(
                  right: 4,
                  top: 4,
                  child: Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [Colors.green, Colors.lightGreen],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(4),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.green.withOpacity(0.3),
                          blurRadius: 2,
                          offset: const Offset(0, 1),
                        ),
                      ],
                      border: Border.all(color: Colors.white, width: 1),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

mixin UserNotiStateMixin<T extends StatefulWidget> on State<T> {
  void refreshCartCount();
}
