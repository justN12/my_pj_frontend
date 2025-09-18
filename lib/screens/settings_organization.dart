import 'dart:convert';
import '../main.dart';
import 'oder_organization.dart';
import 'home_organization.dart';
import 'organization_food.dart';
import 'chat_organization.dart';
import '../config/api_config.dart';
import 'organization_statement.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'settings_organization_detail.dart';
import '../user_button/organizations_navbar.dart';
import 'package:awesome_dialog/awesome_dialog.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SettingsOrganizationScreen extends StatefulWidget {
  final String organizationId;
  final String email;
  const SettingsOrganizationScreen(
      {Key? key, required this.organizationId, required this.email})
      : super(key: key);

  @override
  State<SettingsOrganizationScreen> createState() =>
      _SettingsOrganizationScreenState();
}

class _SettingsOrganizationScreenState
    extends State<SettingsOrganizationScreen> {
  Map<String, dynamic>? _organizationInfo;
  bool _isLoadingOrganizationInfo = true;

  @override
  void initState() {
    super.initState();
    _fetchOrganizationInfo();
  }

  Future<void> _fetchOrganizationInfo() async {
    try {
      final response = await http.post(
        Uri.parse('${ApiConfig.baseUrl}${ApiConfig.getOrganizations}'),
        headers: {'Content-Type': 'application/x-www-form-urlencoded'},
        body: {'organizations_id': widget.organizationId},
      );
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data is List && data.isNotEmpty) {
          setState(() {
            _organizationInfo = data[0];
            _isLoadingOrganizationInfo = false;
          });
        } else {
          setState(() {
            _isLoadingOrganizationInfo = false;
          });
        }
      } else {
        setState(() {
          _isLoadingOrganizationInfo = false;
        });
      }
    } catch (e) {
      setState(() {
        _isLoadingOrganizationInfo = false;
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
            'การตั้งค่าองค์กร',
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
      bottomNavigationBar: OrganizationsNavbar(
        organizationsId: widget.organizationId,
        email: widget.email,
        currentIndex: 4,
      ),
    );
  }

  Widget _buildProfileSection() {
    if (_isLoadingOrganizationInfo) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_organizationInfo == null || _organizationInfo!.isEmpty) {
      return const Center(
          child:
              Text('ไม่พบข้อมูลองค์กร', style: TextStyle(color: Colors.red)));
    }
    final String orgName = _organizationInfo?['organizations_name'] ?? 'องค์กร';
    final String orgImagePath = _organizationInfo?['image_url'] ?? '';
    final String orgImage = orgImagePath.isNotEmpty
        ? (ApiConfig.baseUrl.endsWith('/')
            ? ApiConfig.baseUrl + orgImagePath
            : ApiConfig.baseUrl + '/' + orgImagePath)
        : '';
    final String orgEmail = _organizationInfo?['email'] ?? widget.email;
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
              backgroundImage:
                  orgImage.isNotEmpty ? NetworkImage(orgImage) : null,
              backgroundColor: Colors.grey[300],
              child: (orgImage.isEmpty)
                  ? Icon(Icons.business, color: Colors.grey[600], size: 30)
                  : null,
            ),
          ),
          const SizedBox(width: 20),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  orgName,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  orgEmail,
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
          icon: Icons.business,
          title: 'ข้อมูลองค์กร',
          onTap: () async {
            final result = await Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => SettingsOrganizationDetailScreen(
                  organizationId: widget.organizationId,
                ),
              ),
            );
            if (result == true) {
              setState(() {
                _isLoadingOrganizationInfo = true;
              });
              await _fetchOrganizationInfo();
            }
          },
        ),
        _buildMenuItem(
          icon: Icons.card_giftcard,
          title: 'รายการคำขออาหาร',
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => OderOrganizationScreen(
                  organizationId: widget.organizationId,
                  email: widget.email,
                ),
              ),
            );
          },
        ),
        _buildMenuItem(
          icon: Icons.bar_chart,
          title: 'สรุปการขอรับบริจาค',
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => OrganizationStatementScreen(
                  organizationId: widget.organizationId,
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