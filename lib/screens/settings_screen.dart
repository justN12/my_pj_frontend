import 'dart:convert';
import '../main.dart';
import 'home_screen.dart';
import 'chat_screen.dart';
import 'explore_screen.dart';
import 'user_statement.dart';
import 'oder_user_screen.dart';
import '../config/api_config.dart';
import 'settings_user_detail.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../user_button/user_navbar.dart';
import 'package:awesome_dialog/awesome_dialog.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SettingsScreen extends StatefulWidget {
  final String userId;
  final String email;

  const SettingsScreen({
    Key? key,
    required this.userId,
    required this.email,
  }) : super(key: key);

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  Map<String, dynamic>? _userData;
  bool _isLoadingUserData = true;

  @override
  void initState() {
    super.initState();
    _fetchUserData();
  }

  Future<void> _fetchUserData() async {
    try {
      final response = await http.post(
        Uri.parse('${ApiConfig.baseUrl}${ApiConfig.getUser}'),
        headers: {'Content-Type': 'application/x-www-form-urlencoded'},
        body: {'user_id': widget.userId},
      );

      print('User data response status: ${response.statusCode}');
      print('User data response body: ${response.body}');

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);

        // getUser.php returns an array, so take the first element
        if (data is List && data.isNotEmpty) {
          setState(() {
            _userData = data[0];
            _isLoadingUserData = false;
          });
          print(
              'User data loaded: ${_userData?['first_name']} ${_userData?['last_name']}');
        } else {
          print('No user data found');
          setState(() {
            _isLoadingUserData = false;
          });
        }
      } else {
        print('Failed to load user data: ${response.statusCode}');
        setState(() {
          _isLoadingUserData = false;
        });
      }
    } catch (e) {
      print('Error fetching user data: $e');
      setState(() {
        _isLoadingUserData = false;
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
            'การตั้งค่า',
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
      bottomNavigationBar: UserNavbar(
        userId: widget.userId,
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
              backgroundImage: (_userData?['user_img'] != null &&
                      _userData!['user_img'].toString().isNotEmpty)
                  ? NetworkImage(
                      // ใช้ path img_user/... ไม่ต้องบันทึกเป็น URL เต็ม
                      _userData!['user_img'].toString().startsWith('http')
                          ? _userData!['user_img']
                          : '${ApiConfig.baseUrl}/${_userData!['user_img']}')
                  : null,
              backgroundColor: Colors.grey[300],
              child: (_userData?['user_img'] == null ||
                      _userData!['user_img'].toString().isEmpty)
                  ? Icon(Icons.person, color: Colors.grey[600], size: 30)
                  : null,
            ),
          ),
          const SizedBox(width: 20),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _isLoadingUserData
                      ? 'กำลังโหลด...'
                      : '${_userData?['user_name'] ?? ''} ${_userData?['user_surname'] ?? ''}',
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _isLoadingUserData
                      ? '...'
                      : _userData?['email'] ?? widget.email,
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
          icon: Icons.account_circle_outlined,
          title: 'บัญชีของฉัน',
          onTap: () async {
            final result = await Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) =>
                    SettingsUserDetailScreen(userId: widget.userId),
              ),
            );
            if (result == true) {
              setState(() {
                _isLoadingUserData = true;
              });
              await _fetchUserData();
            }
          },
        ),
        _buildMenuItem(
          icon: Icons.shopping_bag_outlined,
          title: 'รายการของฉัน',
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => OderUserScreen(
                  userId: widget.userId,
                  email: widget.email,
                ),
              ),
            );
          },
        ),
        _buildMenuItem(
          icon: Icons.payment_outlined,
          title: 'สรุปการลดขยะอาหาร',
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => UserStatementScreen(
                  userId: widget.userId,
                  email: widget.email,
                ),
              ),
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
