import 'dart:convert';
import 'reset_password_otp.dart';
import '../config/api_config.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

class ResetPasswordScreen extends StatefulWidget {
  const ResetPasswordScreen({Key? key}) : super(key: key);

  @override
  State<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends State<ResetPasswordScreen> {
  final TextEditingController _emailController = TextEditingController();
  bool _isLoading = false;
  String _message = '';

  Future<void> _handleReset() async {
    setState(() {
      _isLoading = true;
      _message = '';
    });
    final email = _emailController.text.trim();
    if (email.isEmpty) {
      setState(() {
        _message = 'กรุณากรอกอีเมล';
        _isLoading = false;
      });
      return;
    }

    final resp = await http.post(
      Uri.parse('${ApiConfig.baseUrl}/reset_password.php'),
      body: {'email': email},
    );
    if (resp.statusCode == 200) {
      try {
        final data = jsonDecode(resp.body);
        if (data['success'] == true) {
          setState(() {
            _message = '';
          });
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => ResetPasswordOtpScreen(
                email: email,
                otp: data['otp'] ?? '',
              ),
            ),
          );
        } else {
          // เพิ่ม debug log
          print('OTP Error: ${data['message']}');
          setState(() {
            _message = data['message'] ??
                'ส่งรหัส OTP ไม่สำเร็จ กรุณาตรวจสอบอีเมลหรือเซิร์ฟเวอร์';
          });
        }
      } catch (e) {
        print('OTP Exception: $e');
        setState(() {
          _message = 'เกิดข้อผิดพลาด: $e';
        });
      }
    } else {
      print('HTTP Error: ${resp.statusCode} ${resp.body}');
      setState(() {
        _message = 'เกิดข้อผิดพลาดในการเชื่อมต่อ (${resp.statusCode})';
      });
    }
    setState(() {
      _isLoading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: BackButton(color: Colors.black),
        elevation: 0,
        backgroundColor: Colors.white,
        title: const Text(
          'ลืมรหัสผ่าน',
          style: TextStyle(
            color: Colors.black,
            fontWeight: FontWeight.bold,
            fontSize: 20,
          ),
        ),
      ),
      backgroundColor: Colors.white,
      body: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 8),
            const Text(
              'หากท่านลืมรหัสผ่าน',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 16,
                color: Colors.black,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'กรุณาระบุอีเมลของคุณ เพื่อรับรหัสยืนยัน 6 หลักสำหรับตั้งค่ารหัสผ่านใหม่',
              style: TextStyle(
                fontSize: 13,
                color: Colors.black54,
              ),
            ),
            const SizedBox(height: 32),
            Container(
              decoration: BoxDecoration(
                border: Border.all(color: Colors.grey.shade300),
                borderRadius: BorderRadius.circular(12),
                color: Colors.white,
              ),
              child: Row(
                children: [
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 12),
                    child: Icon(Icons.email_outlined,
                        color: Colors.grey, size: 28),
                  ),
                  Expanded(
                    child: TextField(
                      controller: _emailController,
                      decoration: const InputDecoration(
                        border: InputBorder.none,
                        hintText: 'กรุณาป้อนอีเมลของคุณ',
                        hintStyle: TextStyle(color: Colors.grey),
                      ),
                      keyboardType: TextInputType.emailAddress,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 32),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _isLoading ? null : _handleReset,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.black,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  elevation: 0,
                ),
                child: _isLoading
                    ? SizedBox(
                        height: 22,
                        width: 22,
                        child: const CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 2,
                        ),
                      )
                    : const Text(
                        'ส่งรหัสยืนยัน',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
              ),
            ),
            const SizedBox(height: 16),
            if (_message.isNotEmpty)
              Center(
                child: Text(
                  _message,
                  style: TextStyle(
                    color:
                        _message.contains('สำเร็จ') ? Colors.green : Colors.red,
                    fontSize: 14,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }
}
