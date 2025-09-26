import 'dart:convert';
import '../main.dart';
import 'upload_file.dart';
import 'login_screen.dart';
import 'reset_password.dart';
import 'home_restaurants.dart';
import '../config/api_config.dart';
import 'register_restaurants.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'organization_login_screen.dart';
import 'package:awesome_dialog/awesome_dialog.dart';
import 'package:shared_preferences/shared_preferences.dart';

class RestaurantLoginScreen extends StatefulWidget {
  const RestaurantLoginScreen({Key? key}) : super(key: key);

  @override
  _RestaurantLoginScreenState createState() => _RestaurantLoginScreenState();
}

class _RestaurantLoginScreenState extends State<RestaurantLoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[100],
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios, color: Colors.black),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'ลงชื่อเข้าใช้ สำหรับร้านอาหาร',
          style: TextStyle(
            color: Colors.black,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        centerTitle: false,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 40),
                  Text(
                    'อีเมล',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Colors.grey[700],
                    ),
                  ),
                  const SizedBox(height: 8),
                  _buildTextField(
                    controller: _emailController,
                    hintText: 'กรุณาป้อนอีเมลของคุณ',
                    icon: Icons.email_outlined,
                    keyboardType: TextInputType.emailAddress,
                  ),
                  const SizedBox(height: 24),
                  Text(
                    'รหัสผ่าน',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Colors.grey[700],
                    ),
                  ),
                  const SizedBox(height: 8),
                  _buildTextField(
                    controller: _passwordController,
                    hintText: 'กรุณาป้อนรหัสผ่านของคุณ',
                    icon: Icons.lock_outline,
                    isPassword: true,
                  ),
                  const SizedBox(height: 12),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const ResetPasswordScreen(),
                          ),
                        );
                      },
                      style: TextButton.styleFrom(
                        foregroundColor: const Color(0xFFFF7043),
                      ),
                      child: const Text(
                        'ลืมรหัสผ่าน?',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 32),
                  SizedBox(
                    width: double.infinity,
                    height: 55,
                    child: ElevatedButton(
                      onPressed: _handleLogin,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFFF7043),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        elevation: 0,
                      ),
                      child: const Text(
                        'ลงชื่อเข้าใช้',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  Row(
                    children: [
                      Expanded(child: Divider(color: Colors.grey[300])),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16.0),
                        child: Text(
                          'or',
                          style: TextStyle(color: Colors.grey[600]),
                        ),
                      ),
                      Expanded(child: Divider(color: Colors.grey[300])),
                    ],
                  ),
                  const SizedBox(height: 24),
                  SizedBox(
                    width: double.infinity,
                    height: 55,
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Navigator.pushReplacement(
                          context,
                          MaterialPageRoute(
                              builder: (context) => const LoginScreen()),
                        );
                      },
                      style: OutlinedButton.styleFrom(
                        backgroundColor: Colors.black,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        side: BorderSide.none,
                      ),
                      icon: const Icon(Icons.person, size: 24),
                      label: const Text(
                        'ผู้ใช้ทั่วไป',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  // Organization Button
                  SizedBox(
                    width: double.infinity,
                    height: 55,
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) =>
                                const OrganizationLoginScreen(),
                          ),
                        );
                      },
                      style: OutlinedButton.styleFrom(
                        backgroundColor: Colors.black,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        side: BorderSide.none,
                      ),
                      icon: const Icon(Icons.business, size: 24),
                      label: const Text(
                        'องค์กร',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        'ไม่มีบัญชี ?',
                        style: TextStyle(
                          fontSize: 16,
                          color: Colors.grey[700],
                        ),
                      ),
                      TextButton(
                        onPressed: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) =>
                                  const RegisterRestaurantScreen(),
                            ),
                          );
                        },
                        style: TextButton.styleFrom(
                          foregroundColor: const Color(0xFFFF7043),
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                        ),
                        child: const Text(
                          'สมัครใช้งาน',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _handleLogin() async {
    if (_formKey.currentState!.validate()) {
      try {
        final response = await http.post(
          Uri.parse(ApiConfig.baseUrl + ApiConfig.restaurantLogin),
          headers: ApiConfig.headers,
          body: jsonEncode({
            'email': _emailController.text,
            'password': _passwordController.text,
          }),
        );

        print('Login response status: ${response.statusCode}');
        print('Login response body: ${response.body}');

        final data = jsonDecode(response.body);

        // Debug print the received data
        print('Received login data: $data');
        print('Restaurant ID from response: ${data['restaurant_id']}');
        print('Restaurants ID from response: ${data['restaurants_id']}');
        print('block_user_id: ${data['block_user_id']}');
        print('status_id: ${data['status_id']}');
        if (response.statusCode == 200) {
          // เช็ค block_user_id
          if (data['block_user_id']?.toString() == '1') {
            AwesomeDialog(
              context: context,
              dialogType: DialogType.error,
              animType: AnimType.scale,
              title: 'บัญชีถูกบล็อก',
              desc: 'บัญชีของคุณถูกบล็อก ไม่สามารถเข้าสู่ระบบได้',
              btnOkOnPress: () {},
            ).show();
            return;
          }
          // เช็ค status_id == 0
          if (data['status_id']?.toString() == '0') {
            AwesomeDialog(
              context: context,
              dialogType: DialogType.info,
              animType: AnimType.scale,
              title: 'รออนุมัติ',
              desc: 'บัญชีของคุณอยู่ระหว่างการพิจารณา กรุณารอการอนุมัติจากระบบ',
              btnOkOnPress: () {},
            ).show();
            return;
          }
          // เช็ค status_id == 2
          if (data['status_id']?.toString() == '2') {
            AwesomeDialog(
              context: context,
              dialogType: DialogType.error,
              animType: AnimType.scale,
              title: 'บัญชีไม่อนุมัติ',
              desc: 'บัญชีของคุณยังไม่ได้รับการอนุมัติ ไม่สามารถเข้าสู่ระบบได้',
              btnOkOnPress: () {},
            ).show();
            return;
          }
          // เช็ค status_id == 3
          if (data['status_id']?.toString() == '3') {
            AwesomeDialog(
              context: context,
              dialogType: DialogType.warning,
              animType: AnimType.scale,
              title: 'เอกสารไม่ถูกต้อง',
              desc:
                  'บัญชีของคุณไม่อนุมัติเนื่องจากเอกสารไม่ถูกต้อง กรุณาอัปโหลดเอกสารใหม่',
              btnOk: ElevatedButton(
                onPressed: () {
                  Navigator.pop(context); // ปิด dialog
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => UploadFileScreen(
                        userType: 'restaurant',
                        userId: data['restaurant_id']?.toString() ??
                            data['restaurants_id']?.toString() ??
                            '',
                        email: _emailController.text,
                        name: data['restaurants_name'] ?? '',
                      ),
                    ),
                  );
                },
                child: const Text('อัปโหลดเอกสารใหม่'),
              ),
            ).show();
            return;
          }
          AwesomeDialog(
            context: context,
            dialogType: DialogType.success,
            animType: AnimType.scale,
            title: 'เข้าสู่ระบบสำเร็จ',
            desc: 'ยินดีต้อนรับ!',
            autoHide: const Duration(seconds: 1),
          ).show().then((_) async {
            // ไปหน้า Home ร้านอาหาร
            String restaurantId = data['restaurant_id']?.toString() ??
                data['restaurants_id']?.toString() ??
                '0';

            print('Final restaurant ID to use: $restaurantId');

            if (restaurantId == '0' || restaurantId.isEmpty) {
              throw Exception('Invalid restaurant ID received from server');
            }

            if (!context.mounted) return;

            // Save login info
            final prefs = await SharedPreferences.getInstance();
            await prefs.setString('user_type', 'restaurant');
            await prefs.setString('user_id', restaurantId);
            await prefs.setString('email', _emailController.text);

            Navigator.pushReplacement(
              context,
              MaterialPageRoute(
                builder: (context) => HomeRestaurantScreen(
                  restaurantId: restaurantId,
                  email: _emailController.text,
                ),
              ),
            );
          });
        } else {
          AwesomeDialog(
            context: context,
            dialogType: DialogType.error,
            animType: AnimType.scale,
            title: 'เข้าสู่ระบบไม่สำเร็จ',
            desc: data['message'] ?? 'เกิดข้อผิดพลาดในการเข้าสู่ระบบ',
            btnOkOnPress: () {},
          ).show();
        }
      } catch (e) {
        print('Login error: $e');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('เกิดข้อผิดพลาดในการเชื่อมต่อ: $e')),
        );
      }
    }
  }

  void _handleGuestLogin() {
    Navigator.pushNamed(context, '/login');
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String hintText,
    required IconData icon,
    bool isPassword = false,
    TextInputType? keyboardType,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.1),
            blurRadius: 5,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: TextFormField(
        controller: controller,
        obscureText: isPassword ? _obscurePassword : false,
        keyboardType: keyboardType,
        decoration: InputDecoration(
          hintText: hintText,
          hintStyle: TextStyle(color: Colors.grey[400]),
          prefixIcon: Icon(icon, color: Colors.grey),
          suffixIcon: isPassword
              ? IconButton(
                  icon: Icon(
                    _obscurePassword ? Icons.visibility_off : Icons.visibility,
                    color: Colors.grey,
                  ),
                  onPressed: () {
                    setState(() {
                      _obscurePassword = !_obscurePassword;
                    });
                  },
                )
              : null,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide.none,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(color: Colors.grey.shade200),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: Color(0xFFFF7043), width: 1.5),
          ),
          filled: true,
          fillColor: Colors.white,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        ),
        validator: (value) {
          if (value == null || value.isEmpty) {
            return 'กรุณากรอกข้อมูล';
          }
          return null;
        },
      ),
    );
  }
}
