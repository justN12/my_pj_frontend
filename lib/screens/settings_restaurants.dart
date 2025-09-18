import 'dart:convert';
import '../main.dart';
import 'restaurant_post.dart';
import 'home_restaurants.dart';
import 'chat_restaurants.dart';
import '../config/api_config.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'settings_restaurants_detail.dart';
import '../user_button/restaurant_navbar.dart';
import 'package:awesome_dialog/awesome_dialog.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SettingsRestaurantScreen extends StatefulWidget {
  final String restaurantId;
  final String email;

  const SettingsRestaurantScreen({
    Key? key,
    required this.restaurantId,
    required this.email,
  }) : super(key: key);

  @override
  State<SettingsRestaurantScreen> createState() =>
      _SettingsRestaurantScreenState();
}

class _SettingsRestaurantScreenState extends State<SettingsRestaurantScreen> {
  Map<String, dynamic>? _restaurantInfo;
  bool _isLoadingRestaurantInfo = true;

  @override
  void initState() {
    super.initState();
    _fetchRestaurantInfo();
  }

  Future<void> _fetchRestaurantInfo() async {
    try {
      final response = await http.post(
        Uri.parse('${ApiConfig.baseUrl}${ApiConfig.getRestaurants}'),
        headers: {'Content-Type': 'application/x-www-form-urlencoded'},
        body: {'restaurants_id': widget.restaurantId},
      );

      print('Restaurant info response status: ${response.statusCode}');
      print('Restaurant info response body: ${response.body}');

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);

        // getRestaurants.php ส่งกลับมาเป็น array ดังนั้นต้องเอา index แรก
        if (data is List && data.isNotEmpty) {
          setState(() {
            _restaurantInfo = data[0];
            _isLoadingRestaurantInfo = false;
          });
          print(
              'Restaurant info loaded: ${_restaurantInfo?['restaurants_name']}');
        } else {
          print('No restaurant data found');
          setState(() {
            _isLoadingRestaurantInfo = false;
          });
        }
      } else {
        print('Failed to load restaurant info: ${response.statusCode}');
        setState(() {
          _isLoadingRestaurantInfo = false;
        });
      }
    } catch (e) {
      print('Error fetching restaurant info: $e');
      setState(() {
        _isLoadingRestaurantInfo = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        automaticallyImplyLeading: false,
        title: const Padding(
          padding: EdgeInsets.symmetric(horizontal: 8.0),
          child: Text(
            'การตั้งค่าร้านอาหาร',
            style: TextStyle(
              color: Colors.black,
              fontSize: 24,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ),
      body: SingleChildScrollView(
        child: Column(
          children: [
            const SizedBox(height: 20),
            _buildProfileSection(),
            const SizedBox(height: 20),
            _buildMenuSection(),
          ],
        ),
      ),
      bottomNavigationBar: RestaurantNavbar(
        restaurantId: widget.restaurantId,
        email: widget.email,
        currentIndex: 4,
      ),
    );
  }

  Widget _buildProfileSection() {
    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.1),
            spreadRadius: 2,
            blurRadius: 15,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: Colors.grey.withOpacity(0.2),
                  spreadRadius: 2,
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: CircleAvatar(
              radius: 35,
              backgroundImage: _restaurantInfo?['image_url'] != null &&
                      _restaurantInfo!['image_url'].toString().isNotEmpty
                  ? NetworkImage(
                      '${ApiConfig.baseUrl}${_restaurantInfo!['image_url']}')
                  : null,
              backgroundColor: Colors.grey[300],
              child: (_restaurantInfo?['image_url'] == null ||
                      _restaurantInfo!['image_url'].toString().isEmpty)
                  ? Icon(Icons.store, color: Colors.grey[600], size: 30)
                  : null,
            ),
          ),
          const SizedBox(width: 20),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _isLoadingRestaurantInfo
                      ? 'กำลังโหลด...'
                      : _restaurantInfo?['restaurants_name'] ?? 'ร้านอาหาร',
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _isLoadingRestaurantInfo
                      ? '...'
                      : _restaurantInfo?['email'] ?? widget.email,
                  style: const TextStyle(
                    fontSize: 16,
                    color: Colors.grey,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMenuSection() {
    return Column(
      children: [
        _buildMenuItem(
          icon: Icons.store,
          title: 'ข้อมูลร้านอาหาร',
          onTap: () async {
            final result = await Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => SettingsRestaurantDetailScreen(
                  restaurantId: widget.restaurantId,
                ),
              ),
            );
            if (result == true) {
              setState(() {
                _isLoadingRestaurantInfo = true;
              });
              await _fetchRestaurantInfo();
            }
          },
        ),
        _buildMenuItem(
          icon: Icons.fastfood,
          title: 'จัดการเมนูอาหาร',
          onTap: () {
            Navigator.pushReplacement(
              context,
              MaterialPageRoute(
                builder: (context) => RestaurantPostScreen(
                  restaurantId: widget.restaurantId,
                  email: widget.email,
                ),
              ),
            );
          },
        ),
        _buildMenuItem(
          icon: Icons.access_time,
          title: 'เวลาเปิด-ปิดร้าน',
          onTap: () async {
            // --- Popup สำหรับแก้ไขเวลาเปิด/ปิดร้าน ---
            TimeOfDay? openTime;
            TimeOfDay? closeTime;
            if (_restaurantInfo != null) {
              final openStr = _restaurantInfo!['open']?.toString() ?? '';
              final closeStr = _restaurantInfo!['close']?.toString() ?? '';
              if (openStr.isNotEmpty) {
                final parts = openStr.split(':');
                if (parts.length >= 2) {
                  openTime = TimeOfDay(
                      hour: int.tryParse(parts[0]) ?? 9,
                      minute: int.tryParse(parts[1]) ?? 0);
                }
              }
              if (closeStr.isNotEmpty) {
                final parts = closeStr.split(':');
                if (parts.length >= 2) {
                  closeTime = TimeOfDay(
                      hour: int.tryParse(parts[0]) ?? 22,
                      minute: int.tryParse(parts[1]) ?? 0);
                }
              }
            }
            await showDialog(
              context: context,
              builder: (ctx) {
                TimeOfDay? tempOpen = openTime;
                TimeOfDay? tempClose = closeTime;
                return StatefulBuilder(
                  builder: (context, setState) => AlertDialog(
                    title: const Text('เวลาเปิด-ปิดร้านอาหาร'),
                    content: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        ListTile(
                          leading: const Icon(Icons.access_time,
                              color: Colors.orange),
                          title: const Text('เวลาเปิดร้าน'),
                          subtitle: Text(tempOpen != null
                              ? '${tempOpen?.hour.toString().padLeft(2, '0')}:${tempOpen?.minute.toString().padLeft(2, '0')}'
                              : '-'),
                          onTap: () async {
                            final picked = await showTimePicker(
                              context: context,
                              initialTime:
                                  tempOpen ?? TimeOfDay(hour: 9, minute: 0),
                            );
                            if (picked != null)
                              setState(() => tempOpen = picked);
                          },
                        ),
                        ListTile(
                          leading: const Icon(Icons.access_time,
                              color: Colors.orange),
                          title: const Text('เวลาปิดร้าน'),
                          subtitle: Text(tempClose != null
                              ? '${tempClose?.hour.toString().padLeft(2, '0')}:${tempClose?.minute.toString().padLeft(2, '0')}'
                              : '-'),
                          onTap: () async {
                            final picked = await showTimePicker(
                              context: context,
                              initialTime:
                                  tempClose ?? TimeOfDay(hour: 22, minute: 0),
                            );
                            if (picked != null)
                              setState(() => tempClose = picked);
                          },
                        ),
                      ],
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.of(context).pop(),
                        child: const Text('ยกเลิก'),
                      ),
                      ElevatedButton(
                        onPressed: () async {
                          if (tempOpen != null && tempClose != null) {
                            // ส่งข้อมูลไปอัปเดต API (ใช้ setting_restaurant.php)
                            final url = Uri.parse(
                                '${ApiConfig.baseUrl}setting_restaurant.php');
                            final body = {
                              "restaurants_id": widget.restaurantId,
                              "open":
                                  "${tempOpen?.hour.toString().padLeft(2, '0')}:${tempOpen?.minute.toString().padLeft(2, '0')}:00",
                              "close":
                                  "${tempClose?.hour.toString().padLeft(2, '0')}:${tempClose?.minute.toString().padLeft(2, '0')}:00",
                            };
                            final resp = await http.post(url,
                                headers: {'Content-Type': 'application/json'},
                                body: jsonEncode(body));
                            Navigator.of(context).pop();
                            if (resp.statusCode == 200) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                      'อัพเดตเวลาเปิด-ปิดร้านเรียบร้อยแล้ว'),
                                  backgroundColor: Colors.green,
                                ),
                              );
                              await _fetchRestaurantInfo();
                            } else {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                      'อัพเดตเวลาไม่สำเร็จ (${resp.statusCode})'),
                                  backgroundColor: Colors.red,
                                ),
                              );
                            }
                          }
                        },
                        child: const Text('บันทึก'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.orange,
                          foregroundColor: Colors.white,
                        ),
                      ),
                    ],
                  ),
                );
              },
            );
          },
        ),
        const SizedBox(height: 20),
        Container(
          margin: const EdgeInsets.symmetric(horizontal: 16),
          width: double.infinity,
          child: TextButton(
            onPressed: () async {
              AwesomeDialog(
                context: context,
                dialogType: DialogType.question,
                animType: AnimType.scale,
                title: 'ออกจากระบบ',
                desc: 'คุณต้องการออกจากระบบใช่หรือไม่?',
                btnCancelOnPress: () {},
                btnOkText: 'ตกลง',
                btnCancelText: 'ยกเลิก',
                btnOkOnPress: () async {
                  final prefs = await SharedPreferences.getInstance();
                  await prefs.clear();
                  Navigator.pushAndRemoveUntil(
                    context,
                    MaterialPageRoute(builder: (context) => const MyApp()),
                    (route) => false,
                  );
                },
              ).show();
            },
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 12),
              backgroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            child: const Text(
              'ออกจากระบบ',
              style: TextStyle(
                color: Colors.red,
                fontSize: 16,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildMenuItem({
    required IconData icon,
    required String title,
    required VoidCallback onTap,
  }) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.08),
            spreadRadius: 1,
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: ListTile(
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        leading: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Colors.grey[100],
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: Colors.black87, size: 26),
        ),
        title: Text(
          title,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w500,
          ),
        ),
        trailing: const Icon(Icons.arrow_forward_ios, size: 18),
        onTap: onTap,
      ),
    );
  }
}
