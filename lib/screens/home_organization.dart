import 'dart:convert';
import 'organization_food.dart';
import 'oder_organization.dart';
import '../config/api_config.dart';
import 'reataurant_foods_org.dart';
import 'settings_organization.dart';
import 'organization_statement.dart';
import 'package:flutter/material.dart';
import 'organization_food_detail.dart';
import 'package:http/http.dart' as http;
import '../user_button/organizations_navbar.dart';

class HomeOrganizationScreen extends StatefulWidget {
  final String organizationId;
  final String email;
  final String? organizationsName;
  final String? imageUrl;

  const HomeOrganizationScreen({
    Key? key,
    required this.organizationId,
    required this.email,
    this.organizationsName,
    this.imageUrl,
  }) : super(key: key);

  @override
  State<HomeOrganizationScreen> createState() => _HomeOrganizationScreenState();
}

class _HomeOrganizationScreenState extends State<HomeOrganizationScreen> {
  Map<String, dynamic>? _organizationInfo;
  bool _isLoadingOrganizationInfo = true;
  // เปลี่ยนจาก _foodCount เป็น _requestCount
  int _requestCount = 0;
  bool _isLoadingRequestCount = true;
  double _totalSavedWaste = 0;
  bool _isLoadingSavedWaste = true;
  List<dynamic> _freeFoodPosts = [];
  bool _isLoadingFreeFood = true;
  int _currentFreeFoodPage = 0;
  final PageController _freeFoodPageController = PageController();

  @override
  void initState() {
    super.initState();
    _fetchOrganizationInfo();
    _fetchRequestCount(); // เปลี่ยนจาก _fetchFoodCount
    _fetchTotalSavedWaste();
    _fetchFreeFoodPosts();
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

  // --- เพิ่มฟังก์ชันใหม่สำหรับนับ order_organizations_id ---
  Future<void> _fetchRequestCount() async {
    setState(() {
      _isLoadingRequestCount = true;
    });
    try {
      final response = await http.get(
        Uri.parse(
            '${ApiConfig.baseUrl}/oder_organizations.php?organizations_id=${widget.organizationId}'),
        headers: ApiConfig.headers,
      );
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['success'] == true && data['data'] is List) {
          final List<dynamic> orders = data['data'];
          // นับจำนวน order_organizations_id ที่ไม่ null
          final count =
              orders.where((o) => o['order_organizations_id'] != null).length;
          setState(() {
            _requestCount = count;
            _isLoadingRequestCount = false;
          });
        } else {
          setState(() {
            _requestCount = 0;
            _isLoadingRequestCount = false;
          });
        }
      } else {
        setState(() {
          _requestCount = 0;
          _isLoadingRequestCount = false;
        });
      }
    } catch (e) {
      setState(() {
        _requestCount = 0;
        _isLoadingRequestCount = false;
      });
    }
  }

  Future<void> _fetchTotalSavedWaste() async {
    setState(() {
      _isLoadingSavedWaste = true;
    });
    try {
      final response = await http.get(
        Uri.parse(
            '${ApiConfig.baseUrl}/oder_organizations.php?organizations_id=${widget.organizationId}'),
        headers: ApiConfig.headers,
      );
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['success'] == true && data['data'] is List) {
          double sum = 0;
          for (final order in data['data']) {
            final status = order['order_info']?['status'];
            if (status == 3 || status == '3') {
              final post = order['post'] ?? {};
              final savedWaste =
                  double.tryParse(post['saved_waste']?.toString() ?? '0') ?? 0;
              final qty = int.tryParse(
                      order['order_info']?['post_quantity']?.toString() ??
                          '1') ??
                  1;
              sum += savedWaste * qty;
            }
          }
          setState(() {
            _totalSavedWaste = sum;
            _isLoadingSavedWaste = false;
          });
        } else {
          setState(() {
            _totalSavedWaste = 0;
            _isLoadingSavedWaste = false;
          });
        }
      } else {
        setState(() {
          _totalSavedWaste = 0;
          _isLoadingSavedWaste = false;
        });
      }
    } catch (e) {
      setState(() {
        _totalSavedWaste = 0;
        _isLoadingSavedWaste = false;
      });
    }
  }

  Future<void> _fetchFreeFoodPosts() async {
    setState(() {
      _isLoadingFreeFood = true;
    });
    try {
      final response = await http.get(
        Uri.parse(
            '${ApiConfig.baseUrl}${ApiConfig.getRestaurantPosts}?organization_id=${widget.organizationId}'),
        headers: ApiConfig.headers,
      );
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['success'] == true && data['data'] is List) {
          final List<dynamic> posts = data['data'];
          final now = DateTime.now();
          final freePosts = posts.where((post) {
            final priceSpecial = post['price_special'] ?? 0;
            final quantity = post['post_quantity'] ?? 0;
            final restaurant = post['restaurant'];
            final statusId = restaurant?['status_id'];
            final blockUserId = restaurant?['block_user_id'];
            if (statusId == 0 || statusId == 2 || statusId == 3) return false;
            if (blockUserId == 1) return false;
            if (priceSpecial != 0 || quantity <= 0) return false;
            final expStr = post['expiration_date']?.toString() ?? '';
            if (expStr.isEmpty) return true;
            try {
              final parts = expStr.split(' ');
              final dateParts = parts[0].split('/');
              final timeParts =
                  parts.length > 1 ? parts[1].split(':') : ['00', '00', '00'];
              if (dateParts.length == 3 && timeParts.length >= 2) {
                int day = int.parse(dateParts[0]);
                int month = int.parse(dateParts[1]);
                int year = int.parse(dateParts[2]);
                int hour = int.parse(timeParts[0]);
                int minute = int.parse(timeParts[1]);
                int second = timeParts.length > 2 ? int.parse(timeParts[2]) : 0;
                final expDate =
                    DateTime(year, month, day, hour, minute, second);
                return expDate.isAfter(now);
              }
            } catch (_) {}
            return true;
          }).toList();
          setState(() {
            _freeFoodPosts = freePosts;
            _isLoadingFreeFood = false;
          });
        } else {
          setState(() {
            _freeFoodPosts = [];
            _isLoadingFreeFood = false;
          });
        }
      } else {
        setState(() {
          _freeFoodPosts = [];
          _isLoadingFreeFood = false;
        });
      }
    } catch (e) {
      setState(() {
        _freeFoodPosts = [];
        _isLoadingFreeFood = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    // ปรับการแสดงชื่อและรูปภาพองค์กรที่ล็อกอิน
    String orgName = widget.organizationsName ?? '-';
    String orgImage = widget.imageUrl ?? '';
    String orgType = '';
    String orgId = widget.organizationId;
    if (_organizationInfo != null && !_isLoadingOrganizationInfo) {
      orgName =
          _organizationInfo?['organizations_name']?.toString().isNotEmpty ==
                  true
              ? _organizationInfo!['organizations_name']
              : (widget.organizationsName ?? '-');
      orgImage = _organizationInfo?['image_url']?.toString().isNotEmpty == true
          ? _organizationInfo!['image_url']
          : (widget.imageUrl ?? '');
      orgType = _organizationInfo?['type_name'] ?? '';
      if (_organizationInfo?['organizations_id'] != null &&
          _organizationInfo?['organizations_id'].toString().isNotEmpty ==
              true) {
        orgId = _organizationInfo!['organizations_id'].toString();
      } else if (_organizationInfo?['id'] != null &&
          _organizationInfo?['id'].toString().isNotEmpty == true) {
        orgId = _organizationInfo!['id'].toString();
      } else {
        orgId = widget.organizationId;
      }
    }
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        automaticallyImplyLeading: false,
        title: Row(
          children: [
            CircleAvatar(
              radius: 24,
              backgroundImage: (orgImage.isNotEmpty)
                  ? NetworkImage('${ApiConfig.baseUrl}$orgImage')
                  : null,
              backgroundColor: Colors.grey[300],
              child: (orgImage.isEmpty)
                  ? Icon(Icons.business, color: Colors.grey[600], size: 28)
                  : null,
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _isLoadingOrganizationInfo ? 'กำลังโหลด...' : orgName,
                    style: const TextStyle(
                      color: Colors.black,
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (orgType.isNotEmpty)
                    Text(
                      orgType,
                      style: TextStyle(
                        color: Colors.green,
                        fontSize: 14,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          // ...สามารถเพิ่ม notification icon ได้...
        ],
      ),
      body: SingleChildScrollView(
        child: Column(
          children: [
            _buildStatsCards(),
            _buildFreeFoodSection(),
            _buildMenuItems(),
          ],
        ),
      ), // ปิด body: SingleChildScrollView
      bottomNavigationBar: OrganizationsNavbar(
        organizationsId: orgId,
        email: widget.email,
        currentIndex: 0,
      ),
    ); // ปิด Scaffold
  }

  Widget _buildStatsCards() {
    return Container(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: _buildStatCard(
                  'คำขอทั้งหมด',
                  _isLoadingRequestCount ? '...' : '$_requestCount',
                  Colors.blue,
                  Icons.card_giftcard,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: _buildStatCard(
                  'ขยะอาหารที่ลดได้',
                  _isLoadingSavedWaste
                      ? '...'
                      : '${_totalSavedWaste.toStringAsFixed(2)} kg',
                  Colors.green,
                  Icons.eco,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatCard(
      String title, String value, Color color, IconData icon) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.1),
            spreadRadius: 1,
            blurRadius: 6,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              color: Colors.grey[600],
              fontSize: 14,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              color: color,
              fontSize: 24,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMenuItems() {
    final List<Map<String, dynamic>> menuItems = [
      {'title': 'คำขอรับบริจาค', 'icon': Icons.restaurant_menu},
      {'title': 'สรุปการขอรับบริจาค', 'icon': Icons.list_alt},
      {'title': 'การตั้งค่าองค์กร', 'icon': Icons.settings},
    ];

    // กำหนด orgId ใน scope นี้
    String orgId = widget.organizationId;
    if (_organizationInfo != null && !_isLoadingOrganizationInfo) {
      if (_organizationInfo?['organizations_id'] != null &&
          _organizationInfo?['organizations_id'].toString().isNotEmpty ==
              true) {
        orgId = _organizationInfo!['organizations_id'].toString();
      } else if (_organizationInfo?['id'] != null &&
          _organizationInfo?['id'].toString().isNotEmpty == true) {
        orgId = _organizationInfo!['id'].toString();
      }
    }

    return Container(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'เมนูจัดการองค์กร',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 16),
          ...menuItems.asMap().entries.map((entry) {
            final i = entry.key;
            final item = entry.value;
            return _buildMenuItem(
              item['title'] as String,
              item['icon'] as IconData,
              onTap: () {
                if (i == 0) {
                  // ไปหน้า oder_organization.dart
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => OderOrganizationScreen(
                        organizationId: orgId,
                        email: widget.email,
                      ),
                    ),
                  );
                } else if (i == 1) {
                  // ไปหน้า organization_statement.dart
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => OrganizationStatementScreen(
                        organizationId: orgId,
                        email: widget.email,
                      ),
                    ),
                  );
                } else if (i == 2) {
                  // ไปหน้า settings_organization.dart
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => SettingsOrganizationScreen(
                        organizationId: orgId,
                        email: widget.email,
                      ),
                    ),
                  );
                }
                // รายการอื่นๆ ยังไม่ทำ
              },
            );
          }),
        ],
      ),
    );
  }

  Widget _buildMenuItem(String title, IconData icon, {VoidCallback? onTap}) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.1),
            spreadRadius: 1,
            blurRadius: 6,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: ListTile(
        leading: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Colors.deepOrange.withOpacity(0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, color: Colors.deepOrange),
        ),
        title: Text(
          title,
          style: const TextStyle(
            fontWeight: FontWeight.w500,
          ),
        ),
        trailing: const Icon(Icons.arrow_forward_ios, size: 16),
        onTap: onTap,
      ),
    );
  }

  Widget _buildFreeFoodSection() {
    if (_isLoadingFreeFood) {
      return Center(child: CircularProgressIndicator());
    }
    if (_freeFoodPosts.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(24.0),
        child: Center(
            child: Text('ไม่มีอาหารฟรีในขณะนี้',
                style: TextStyle(fontSize: 16, color: Colors.grey[600]))),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 12.0),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('อาหารฟรี',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
              GestureDetector(
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => OrganizationFoodScreen(
                        organizationId: widget.organizationId,
                        email: widget.email,
                      ),
                    ),
                  );
                },
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [Colors.orange.shade50, Colors.orange.shade100],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(25),
                    border: Border.all(color: Colors.orange.shade200, width: 1),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.orange.withOpacity(0.1),
                        spreadRadius: 1,
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Text('ดูทั้งหมด',
                      style: TextStyle(
                          color: Colors.orange.shade700,
                          fontWeight: FontWeight.w700,
                          fontSize: 14)),
                ),
              ),
            ],
          ),
        ),
        SizedBox(
          height: 380,
          child: PageView.builder(
            controller: _freeFoodPageController,
            itemCount: _freeFoodPosts.length,
            onPageChanged: (index) {
              setState(() {
                _currentFreeFoodPage = index;
              });
            },
            itemBuilder: (context, index) {
              final post = _freeFoodPosts[index];
              String imagePath = '';
              if (post['img_path'] != null &&
                  post['img_path'] is List &&
                  (post['img_path'] as List).isNotEmpty &&
                  (post['img_path'][0]['img_path'] != null)) {
                imagePath =
                    '${ApiConfig.baseUrl}${post['img_path'][0]['img_path']}';
              }
              String shopName = post['restaurant']?['restaurants_name'] ?? '-';
              String profileImagePath = post['restaurant']?['image_url'] != null
                  ? '${ApiConfig.baseUrl}${post['restaurant']['image_url']}'
                  : '';
              String originalPrice = post['price_normal']?.toString() ?? '0';
              String quantity = post['post_quantity']?.toString() ?? '0';
              int qty = int.tryParse(quantity) ?? 0;
              bool isExpired = false;
              if (post['expiration_date'] != null &&
                  post['expiration_date'].toString().isNotEmpty) {
                try {
                  final expStr = post['expiration_date'].toString();
                  final parts = expStr.split(' ');
                  final dateParts = parts[0].split('/');
                  final timeParts = parts.length > 1
                      ? parts[1].split(':')
                      : ['00', '00', '00'];
                  if (dateParts.length == 3 && timeParts.length >= 2) {
                    int day = int.parse(dateParts[0]);
                    int month = int.parse(dateParts[1]);
                    int year = int.parse(dateParts[2]);
                    int hour = int.parse(timeParts[0]);
                    int minute = int.parse(timeParts[1]);
                    int second =
                        timeParts.length > 2 ? int.parse(timeParts[2]) : 0;
                    final expDate =
                        DateTime(year, month, day, hour, minute, second);
                    final now = DateTime.now();
                    isExpired = !expDate.isAfter(now);
                  }
                } catch (_) {}
              }
              bool isClosed = false;
              if (post['restaurant'] != null &&
                  post['restaurant']['close_time'] != null) {
                try {
                  final closeTimeStr =
                      post['restaurant']['close_time'].toString();
                  final now = DateTime.now();
                  final closeParts = closeTimeStr.split(':');
                  if (closeParts.length >= 2) {
                    final closeTime = DateTime(
                      now.year,
                      now.month,
                      now.day,
                      int.parse(closeParts[0]),
                      int.parse(closeParts[1]),
                      closeParts.length > 2 ? int.parse(closeParts[2]) : 0,
                    );
                    isClosed = now.isAfter(closeTime);
                  }
                } catch (_) {}
              }
              return GestureDetector(
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => OrganizationFoodDetailScreen(
                        foodPost: post,
                        organizationId: widget.organizationId,
                        email: widget.email,
                      ),
                    ),
                  );
                },
                child: Container(
                  margin: const EdgeInsets.only(
                      left: 24, right: 24, top: 12, bottom: 8),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(24),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.08),
                        spreadRadius: 0,
                        blurRadius: 24,
                        offset: const Offset(0, 12),
                      ),
                      BoxShadow(
                        color: Colors.black.withOpacity(0.04),
                        spreadRadius: 0,
                        blurRadius: 8,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Stack(
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Stack(
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.vertical(
                                    top: Radius.circular(24)),
                                child: imagePath.isNotEmpty
                                    ? Image.network(imagePath,
                                        height: 200,
                                        width: double.infinity,
                                        fit: BoxFit.cover)
                                    : Container(
                                        height: 200,
                                        color: Colors.grey[200],
                                        child: Center(
                                            child: Icon(Icons.restaurant_menu,
                                                size: 48,
                                                color: Colors.grey[400]))),
                              ),
                              if (isClosed)
                                Positioned.fill(
                                  child: Container(
                                    decoration: BoxDecoration(
                                      color: Colors.black.withOpacity(0.45),
                                      borderRadius: BorderRadius.vertical(
                                          top: Radius.circular(24)),
                                    ),
                                    child: Center(
                                      child: Text(
                                        'ร้านปิด',
                                        style: TextStyle(
                                          color: Colors.red,
                                          fontSize: 48,
                                          fontWeight: FontWeight.bold,
                                          shadows: [
                                            Shadow(
                                              color: Colors.black26,
                                              blurRadius: 8,
                                              offset: Offset(0, 2),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              if (!isClosed && qty == 0)
                                Positioned.fill(
                                  child: Container(
                                    decoration: BoxDecoration(
                                      color: Colors.black.withOpacity(0.45),
                                      borderRadius: BorderRadius.vertical(
                                          top: Radius.circular(24)),
                                    ),
                                    child: Center(
                                      child: Text(
                                        'ของหมด',
                                        style: TextStyle(
                                          color: Colors.red,
                                          fontSize: 48,
                                          fontWeight: FontWeight.bold,
                                          shadows: [
                                            Shadow(
                                              color: Colors.black26,
                                              blurRadius: 8,
                                              offset: Offset(0, 2),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              if (!isClosed && isExpired)
                                Positioned.fill(
                                  child: Container(
                                    decoration: BoxDecoration(
                                      color: Colors.black.withOpacity(0.45),
                                      borderRadius: BorderRadius.vertical(
                                          top: Radius.circular(24)),
                                    ),
                                    child: Center(
                                      child: Text(
                                        'หมดอายุ',
                                        style: TextStyle(
                                          color: Colors.red,
                                          fontSize: 48,
                                          fontWeight: FontWeight.bold,
                                          shadows: [
                                            Shadow(
                                              color: Colors.black26,
                                              blurRadius: 8,
                                              offset: Offset(0, 2),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          Padding(
                            padding: const EdgeInsets.all(20.0),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(post['post_name'] ?? '-',
                                    style: const TextStyle(
                                        fontSize: 20,
                                        fontWeight: FontWeight.bold,
                                        color: Color(0xFF2D3748),
                                        height: 1.3),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis),
                                const SizedBox(height: 16),
                                Row(
                                  children: [
                                    Container(
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(50),
                                        border: Border.all(
                                            color: Colors.white, width: 3),
                                        boxShadow: [
                                          BoxShadow(
                                            color:
                                                Colors.black.withOpacity(0.1),
                                            spreadRadius: 0,
                                            blurRadius: 8,
                                            offset: const Offset(0, 2),
                                          ),
                                        ],
                                      ),
                                      child: GestureDetector(
                                        onTap: () {
                                          if (post['restaurant'] != null) {
                                            Navigator.push(
                                              context,
                                              MaterialPageRoute(
                                                builder: (context) =>
                                                    RestaurantFoodsOrg(
                                                  restaurant:
                                                      post['restaurant'],
                                                  organizationId:
                                                      widget.organizationId,
                                                  email: widget.email,
                                                ),
                                              ),
                                            );
                                          }
                                        },
                                        child: CircleAvatar(
                                          backgroundImage: profileImagePath
                                                  .isNotEmpty
                                              ? NetworkImage(profileImagePath)
                                              : null,
                                          radius: 25,
                                          backgroundColor: Colors.green.shade50,
                                          child: profileImagePath.isEmpty
                                              ? Icon(Icons.store,
                                                  size: 24,
                                                  color: Colors.green.shade400)
                                              : null,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          RichText(
                                            text: TextSpan(
                                              children: [
                                                const TextSpan(
                                                  text: 'ร้าน ',
                                                  style: TextStyle(
                                                      fontSize: 15,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                      color: Color(0xFF4A5568)),
                                                ),
                                                TextSpan(
                                                  text: shopName,
                                                  style: const TextStyle(
                                                      fontSize: 15,
                                                      fontWeight:
                                                          FontWeight.bold,
                                                      color: Color.fromARGB(
                                                          255, 255, 123, 0)),
                                                ),
                                              ],
                                            ),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                          const SizedBox(height: 4),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 8, vertical: 3),
                                            decoration: BoxDecoration(
                                              color: const Color(0xFFF59E0B)
                                                  .withOpacity(0.1),
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                              border: Border.all(
                                                  color: const Color(0xFFF59E0B)
                                                      .withOpacity(0.3),
                                                  width: 1),
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                const Icon(Icons.inventory_2,
                                                    size: 12,
                                                    color: Color(0xFFF59E0B)),
                                                const SizedBox(width: 4),
                                                Text('เหลือ $quantity ชิ้น',
                                                    style: const TextStyle(
                                                        fontSize: 11,
                                                        color:
                                                            Color(0xFFF59E0B),
                                                        fontWeight:
                                                            FontWeight.w600)),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.end,
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 8, vertical: 3),
                                          decoration: BoxDecoration(
                                            color: Colors.grey.shade100,
                                            borderRadius:
                                                BorderRadius.circular(12),
                                          ),
                                          child: Text(
                                              'ราคาเดิม ฿$originalPrice',
                                              style: TextStyle(
                                                  fontSize: 11,
                                                  color: Colors.grey[600],
                                                  fontWeight: FontWeight.w500)),
                                        ),
                                        const SizedBox(height: 6),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 16, vertical: 8),
                                          decoration: BoxDecoration(
                                            gradient: const LinearGradient(
                                              colors: [
                                                Color(0xFF10B981),
                                                Color(0xFF059669)
                                              ],
                                              begin: Alignment.topLeft,
                                              end: Alignment.bottomRight,
                                            ),
                                            borderRadius:
                                                BorderRadius.circular(16),
                                            boxShadow: [
                                              BoxShadow(
                                                color: const Color(0xFF10B981)
                                                    .withOpacity(0.3),
                                                spreadRadius: 0,
                                                blurRadius: 8,
                                                offset: const Offset(0, 2),
                                              ),
                                            ],
                                          ),
                                          child: const Text('ฟรี',
                                              style: TextStyle(
                                                  fontSize: 16,
                                                  fontWeight: FontWeight.bold,
                                                  color: Colors.white)),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      Positioned(
                        top: 16,
                        right: 16,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 8),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [Color(0xFF10B981), Color(0xFF059669)],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            borderRadius: BorderRadius.circular(20),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFF10B981).withOpacity(0.4),
                                spreadRadius: 0,
                                blurRadius: 12,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: const Text('ฟรี!',
                              style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                  letterSpacing: 0.5)),
                        ),
                      ),
                      if (qty == 0 && !isClosed) ...[
                        Positioned.fill(
                          child: Container(
                            decoration: BoxDecoration(
                              color: Colors.black.withOpacity(0.45),
                              borderRadius: BorderRadius.circular(24),
                            ),
                          ),
                        ),
                        Positioned.fill(
                          child: Center(
                            child: Text(
                              'ของหมด',
                              style: TextStyle(
                                color: Colors.red,
                                fontSize: 48,
                                fontWeight: FontWeight.bold,
                                shadows: [
                                  Shadow(
                                    color: Colors.black26,
                                    blurRadius: 8,
                                    offset: Offset(0, 2),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ] else if (isExpired && !isClosed) ...[
                        Positioned.fill(
                          child: Container(
                            decoration: BoxDecoration(
                              color: Colors.black.withOpacity(0.45),
                              borderRadius: BorderRadius.circular(24),
                            ),
                          ),
                        ),
                        Positioned.fill(
                          child: Center(
                            child: Text(
                              'หมดอายุ',
                              style: TextStyle(
                                color: Colors.red,
                                fontSize: 48,
                                fontWeight: FontWeight.bold,
                                shadows: [
                                  Shadow(
                                    color: Colors.black26,
                                    blurRadius: 8,
                                    offset: Offset(0, 2),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(_freeFoodPosts.length, (index) {
            return GestureDetector(
              onTap: () {
                _freeFoodPageController.animateToPage(
                  index,
                  duration: Duration(milliseconds: 400),
                  curve: Curves.ease,
                );
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 400),
                margin: const EdgeInsets.symmetric(horizontal: 5.0),
                width: index == _currentFreeFoodPage ? 32.0 : 10.0,
                height: 10.0,
                decoration: BoxDecoration(
                  gradient: index == _currentFreeFoodPage
                      ? LinearGradient(colors: [
                          Colors.orange.shade400,
                          Colors.orange.shade600
                        ])
                      : null,
                  color:
                      index == _currentFreeFoodPage ? null : Colors.grey[300],
                  borderRadius: BorderRadius.circular(6),
                  boxShadow: index == _currentFreeFoodPage
                      ? [
                          BoxShadow(
                            color: Colors.orange.withOpacity(0.4),
                            spreadRadius: 1,
                            blurRadius: 6,
                            offset: const Offset(0, 2),
                          ),
                        ]
                      : null,
                ),
              ),
            );
          }),
        ),
        SizedBox(height: 8),
      ],
    );
  }
}
