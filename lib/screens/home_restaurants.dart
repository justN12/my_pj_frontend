import 'dart:convert';
import 'restaurant_post.dart';
import 'chat_restaurants.dart';
import '../config/api_config.dart';
import 'settings_restaurants.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../user_button/restaurant_navbar.dart';
import 'oder_restaurant.dart'; // เพิ่มบรรทัดนี้
import 'restaurant_statement.dart'; // นำเข้าไฟล์รายงานยอดขาย

class HomeRestaurantScreen extends StatefulWidget {
  final String restaurantId;
  final String email;

  const HomeRestaurantScreen({
    Key? key,
    required this.restaurantId,
    required this.email,
  }) : super(key: key);

  @override
  State<HomeRestaurantScreen> createState() => _HomeRestaurantScreenState();
}

class _HomeRestaurantScreenState extends State<HomeRestaurantScreen> {
  Map<String, dynamic>? _restaurantInfo;
  bool _isLoadingRestaurantInfo = true;
  int _foodCount = 0;
  bool _isLoadingFoodCount = true;
  int _orderGroupCount = 0;
  bool _isLoadingOrderGroupCount = true;
  double _totalIncome = 0;
  bool _isLoadingIncome = true;
  double _totalSavedWaste = 0;
  bool _isLoadingSavedWaste = true;

  @override
  void initState() {
    super.initState();
    // Debug print restaurant ID when screen loads
    print(
        'HomeRestaurantScreen initialized with restaurantId: ${widget.restaurantId}');
    print('HomeRestaurantScreen initialized with email: ${widget.email}');
    _fetchRestaurantInfo();
    _fetchFoodCount();
    _fetchOrderGroupCount();
    _fetchTotalIncome();
    _fetchTotalSavedWaste();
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

  Future<void> _fetchFoodCount() async {
    setState(() {
      _isLoadingFoodCount = true;
    });
    try {
      final response = await http.get(
        Uri.parse(
            '${ApiConfig.baseUrl}${ApiConfig.getRestaurantPosts}?restaurant_id=${widget.restaurantId}'),
        headers: ApiConfig.headers,
      );
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['success'] == true && data['data'] is List) {
          setState(() {
            _foodCount = (data['data'] as List).length;
            _isLoadingFoodCount = false;
          });
        } else {
          setState(() {
            _foodCount = 0;
            _isLoadingFoodCount = false;
          });
        }
      } else {
        setState(() {
          _foodCount = 0;
          _isLoadingFoodCount = false;
        });
      }
    } catch (e) {
      setState(() {
        _foodCount = 0;
        _isLoadingFoodCount = false;
      });
    }
  }

  Future<void> _fetchOrderGroupCount() async {
    setState(() {
      _isLoadingOrderGroupCount = true;
    });
    try {
      final response = await http.get(
        Uri.parse(
            '${ApiConfig.baseUrl}${ApiConfig.orderUser}?restaurant_id=${widget.restaurantId}'),
        headers: ApiConfig.headers,
      );
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['success'] == true && data['data'] is List) {
          final List<dynamic> orders = data['data'];
          final Set<String> orderNbSet = {};
          for (final order in orders) {
            final orderInfo = order['order_info'] ?? {};
            final orderNb = orderInfo['order_nb']?.toString() ?? '';
            final status = orderInfo['status'];
            if (orderNb.isNotEmpty && (status == 0 || status == '0')) {
              orderNbSet.add(orderNb);
            }
          }
          setState(() {
            _orderGroupCount = orderNbSet.length;
            _isLoadingOrderGroupCount = false;
          });
        } else {
          setState(() {
            _orderGroupCount = 0;
            _isLoadingOrderGroupCount = false;
          });
        }
      } else {
        setState(() {
          _orderGroupCount = 0;
          _isLoadingOrderGroupCount = false;
        });
      }
    } catch (e) {
      setState(() {
        _orderGroupCount = 0;
        _isLoadingOrderGroupCount = false;
      });
    }
  }

  Future<void> _fetchTotalIncome() async {
    setState(() {
      _isLoadingIncome = true;
    });
    try {
      // --- order_user.php ---
      final responseUser = await http.get(
        Uri.parse(
            '${ApiConfig.baseUrl}${ApiConfig.orderUser}?restaurant_id=${widget.restaurantId}'),
        headers: ApiConfig.headers,
      );
      // --- oder_organizations.php ---
      final responseOrg = await http.get(
        Uri.parse(
            '${ApiConfig.baseUrl}oder_organizations.php?restaurant_id=${widget.restaurantId}'),
        headers: ApiConfig.headers,
      );
      double sum = 0;
      if (responseUser.statusCode == 200) {
        final data = jsonDecode(responseUser.body);
        if (data['success'] == true && data['data'] is List) {
          for (final order in data['data']) {
            final orderInfo = order['order_info'] ?? {};
            final status = orderInfo['status'];
            if (status == 3 || status == '3') {
              final post = order['post'] ?? {};
              final priceSpecial =
                  double.tryParse(post['price_special']?.toString() ?? '0') ??
                      0;
              final qty =
                  int.tryParse(orderInfo['post_quantity']?.toString() ?? '1') ??
                      1;
              sum += priceSpecial * qty;
            }
          }
        }
      }
      if (responseOrg.statusCode == 200) {
        final data = jsonDecode(responseOrg.body);
        if (data['success'] == true && data['data'] is List) {
          for (final order in data['data']) {
            final orderInfo = order['order_info'] ?? {};
            final status = orderInfo['status'];
            if (status == 3 || status == '3') {
              final post = order['post'] ?? {};
              final priceSpecial =
                  double.tryParse(post['price_special']?.toString() ?? '0') ??
                      0;
              final qty =
                  int.tryParse(orderInfo['post_quantity']?.toString() ?? '1') ??
                      1;
              sum += priceSpecial * qty;
            }
          }
        }
      }
      setState(() {
        _totalIncome = sum;
        _isLoadingIncome = false;
      });
    } catch (e) {
      setState(() {
        _totalIncome = 0;
        _isLoadingIncome = false;
      });
    }
  }

  Future<void> _fetchTotalSavedWaste() async {
    setState(() {
      _isLoadingSavedWaste = true;
    });
    try {
      // --- order_user.php ---
      final responseUser = await http.get(
        Uri.parse(
            '${ApiConfig.baseUrl}${ApiConfig.orderUser}?restaurant_id=${widget.restaurantId}'),
        headers: ApiConfig.headers,
      );
      // --- oder_organizations.php ---
      final responseOrg = await http.get(
        Uri.parse(
            '${ApiConfig.baseUrl}oder_organizations.php?restaurant_id=${widget.restaurantId}'),
        headers: ApiConfig.headers,
      );
      double sum = 0;
      if (responseUser.statusCode == 200) {
        final data = jsonDecode(responseUser.body);
        if (data['success'] == true && data['data'] is List) {
          for (final order in data['data']) {
            final orderInfo = order['order_info'] ?? {};
            final status = orderInfo['status'];
            if (status == 3 || status == '3') {
              final post = order['post'] ?? {};
              final savedWaste =
                  double.tryParse(post['saved_waste']?.toString() ?? '0') ?? 0;
              final qty =
                  int.tryParse(orderInfo['post_quantity']?.toString() ?? '1') ??
                      1;
              sum += savedWaste * qty;
            }
          }
        }
      }
      if (responseOrg.statusCode == 200) {
        final data = jsonDecode(responseOrg.body);
        if (data['success'] == true && data['data'] is List) {
          for (final order in data['data']) {
            final orderInfo = order['order_info'] ?? {};
            final status = orderInfo['status'];
            if (status == 3 || status == '3') {
              final post = order['post'] ?? {};
              final savedWaste =
                  double.tryParse(post['saved_waste']?.toString() ?? '0') ?? 0;
              final qty =
                  int.tryParse(orderInfo['post_quantity']?.toString() ?? '1') ??
                      1;
              sum += savedWaste * qty;
            }
          }
        }
      }
      setState(() {
        _totalSavedWaste = sum;
        _isLoadingSavedWaste = false;
      });
    } catch (e) {
      setState(() {
        _totalSavedWaste = 0;
        _isLoadingSavedWaste = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    // เช็คสถานะร้านเปิด/ปิด
    String openStatus = 'เปิดอยู่';
    Color openStatusColor = Colors.green;
    if (_restaurantInfo != null) {
      final openTimeStr = _restaurantInfo?['open']?.toString() ??
          _restaurantInfo?['open_time']?.toString() ??
          '';
      final closeTimeStr = _restaurantInfo?['close']?.toString() ??
          _restaurantInfo?['close_time']?.toString() ??
          '';
      if (openTimeStr.isNotEmpty && closeTimeStr.isNotEmpty) {
        try {
          final now = DateTime.now();
          final openParts = openTimeStr.split(':');
          final closeParts = closeTimeStr.split(':');
          final openDt = DateTime(now.year, now.month, now.day,
              int.parse(openParts[0]), int.parse(openParts[1]));
          final closeDt = DateTime(now.year, now.month, now.day,
              int.parse(closeParts[0]), int.parse(closeParts[1]));
          if (now.isBefore(openDt) || now.isAfter(closeDt)) {
            openStatus = 'ร้านปิด';
            openStatusColor = Colors.red;
          }
        } catch (_) {}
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
              radius: 20,
              backgroundImage: _restaurantInfo?['image_url'] != null &&
                      _restaurantInfo!['image_url'].toString().isNotEmpty
                  ? NetworkImage(
                      '${ApiConfig.baseUrl}${_restaurantInfo!['image_url']}')
                  : null,
              backgroundColor: Colors.grey[300],
              child: (_restaurantInfo?['image_url'] == null ||
                      _restaurantInfo!['image_url'].toString().isEmpty)
                  ? Icon(Icons.store, color: Colors.grey[600])
                  : null,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _isLoadingRestaurantInfo
                        ? 'กำลังโหลด...'
                        : _restaurantInfo?['restaurants_name'] ??
                            'ร้านอาหาร (ID: ${widget.restaurantId})',
                    style: const TextStyle(
                      color: Colors.black,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    openStatus,
                    style: TextStyle(
                      color: openStatusColor,
                      fontSize: 14,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          _buildNotificationIcon(),
          const SizedBox(width: 8),
        ],
      ),
      body: SingleChildScrollView(
        child: Column(
          children: [
            _buildStatsCards(),
            _buildMenuItems(),
          ],
        ),
      ),
      bottomNavigationBar: RestaurantNavbar(
        restaurantId: widget.restaurantId,
        email: widget.email,
        currentIndex: 0,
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

  Widget _buildStatsCards() {
    return Container(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: _buildStatCard(
                  'คำสั่งซื้อและคำขอ',
                  _isLoadingOrderGroupCount ? '...' : '$_orderGroupCount',
                  Colors.blue,
                  Icons.shopping_bag,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: _buildStatCard(
                  'รายได้ทั้งหมด',
                  _isLoadingIncome
                      ? '...'
                      : '฿${_totalIncome.toStringAsFixed(0)}',
                  Colors.green,
                  Icons.monetization_on,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _buildStatCard(
                  'รายการอาหารทั้งหมด',
                  _isLoadingFoodCount ? '...' : '$_foodCount',
                  Colors.orange,
                  Icons.restaurant,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: _buildStatCard(
                  'ขยะอาหารที่ลดได้',
                  _isLoadingSavedWaste
                      ? '...'
                      : '${_totalSavedWaste.toStringAsFixed(2)} kg',
                  Colors.purple,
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
          Icon(icon, color: color, size: 24),
          const SizedBox(height: 12),
          Text(
            value,
            style: TextStyle(
              color: color,
              fontSize: 24,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            title,
            style: TextStyle(
              color: Colors.grey[600],
              fontSize: 14,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMenuItems() {
    final List<Map<String, dynamic>> menuItems = [
      {'title': 'จัดการรายการอาหาร', 'icon': Icons.restaurant_menu},
      {'title': 'รายการคำสั่งซื้อเเละคำขอ', 'icon': Icons.list_alt},
      {'title': 'รายงานยอดขาย', 'icon': Icons.bar_chart},
      {'title': 'การตั้งค่าร้าน', 'icon': Icons.settings},
    ];

    return Container(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'เมนูจัดการร้าน',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 16),
          ...menuItems.map((item) => _buildMenuItem(
                item['title'] as String,
                item['icon'] as IconData,
              )),
        ],
      ),
    );
  }

  Widget _buildMenuItem(String title, IconData icon) {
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
        onTap: () {
          if (title == 'การตั้งค่าร้าน') {
            Navigator.pushReplacement(
              context,
              MaterialPageRoute(
                builder: (context) => SettingsRestaurantScreen(
                  restaurantId: widget.restaurantId,
                  email: widget.email,
                ),
              ),
            );
          } else if (title == 'จัดการรายการอาหาร') {
            Navigator.pushReplacement(
              context,
              MaterialPageRoute(
                builder: (context) => RestaurantPostScreen(
                  restaurantId: widget.restaurantId,
                  email: widget.email,
                ),
              ),
            );
          } else if (title == 'รายการคำสั่งซื้อเเละคำขอ') {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => OderRestaurantScreen(
                  restaurantId: widget.restaurantId,
                  email: widget.email,
                ),
              ),
            );
          } else if (title == 'รายงานยอดขาย') {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => RestaurantStatementScreen(
                  restaurantId: widget.restaurantId,
                  email: widget.email,
                ),
              ),
            );
          }
        },
      ),
    );
  }
}
