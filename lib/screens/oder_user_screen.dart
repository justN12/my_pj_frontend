import 'dart:convert';
import '../config/api_config.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../user_button/user_navbar.dart';
import '../screens/oder_user.dart' as detail; // ใช้ alias 'detail'
// เพิ่ม import ที่จำเป็น

class OderUserScreen extends StatefulWidget {
  final String userId;
  final String email;
  final int selectedStatus; // เพิ่ม parameter

  const OderUserScreen({
    Key? key,
    required this.userId,
    required this.email,
    this.selectedStatus = -1, // default = ทั้งหมด
  }) : super(key: key);

  @override
  State<OderUserScreen> createState() => _OderUserScreenState();
}

class _OderUserScreenState extends State<OderUserScreen> {
  List<Map<String, dynamic>> _orders = [];
  bool _isLoadingOrders = false;
  String? _errorOrderMessage;
  String _searchText = '';
  final TextEditingController _searchController = TextEditingController();

  int _selectedStatus = -1;
  @override
  void initState() {
    super.initState();
    _selectedStatus = widget.selectedStatus; // set จาก parameter
    fetchOrders();
  }

  Future<void> fetchOrders() async {
    setState(() {
      _isLoadingOrders = true;
      _errorOrderMessage = null;
    });
    final url = Uri.parse(
      ApiConfig.baseUrl + ApiConfig.orderUser + '?user_id=${widget.userId}',
    );
    try {
      final response = await http.get(url, headers: ApiConfig.headers);
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success'] == true) {
          final List<dynamic> rawList = data['data'] ?? [];
          final List<Map<String, dynamic>> mapped =
              rawList.map((e) => Map<String, dynamic>.from(e as Map)).toList();
          setState(() {
            _orders = mapped;
            _isLoadingOrders = false;
            _errorOrderMessage = null;
          });
        } else {
          setState(() {
            _isLoadingOrders = false;
            _errorOrderMessage = "เกิดข้อผิดพลาดในการดึงข้อมูล";
          });
        }
      } else {
        setState(() {
          _isLoadingOrders = false;
          _errorOrderMessage =
              "เกิดข้อผิดพลาดในการเชื่อมต่อ (${response.statusCode})";
        });
      }
    } catch (e) {
      setState(() {
        _isLoadingOrders = false;
        _errorOrderMessage = "เกิดข้อผิดพลาดในการเชื่อมต่อ";
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    // --- Group orders by order_nb ---
    Map<String, List<Map<String, dynamic>>> groupedOrders = {};
    for (var order in _orders) {
      final orderInfo = order['order_info'] ?? {};
      final orderNb = orderInfo['order_nb']?.toString() ?? '';
      if (orderNb.isEmpty) continue;
      groupedOrders.putIfAbsent(orderNb, () => []).add(order);
    }

    // ฟิลเตอร์ตามสถานะและ search
    List<List<Map<String, dynamic>>> filteredGroups =
        groupedOrders.values.where((group) {
      // กรองสถานะ
      if (_selectedStatus != -1) {
        final hasStatus = group.any((order) {
          final statusRaw = order['order_info']?['status']?.toString() ?? '0';
          int status = int.tryParse(statusRaw) ?? 0;
          if (_selectedStatus == 3) {
            return status == 3;
          } else if (_selectedStatus == 2) {
            // เพิ่มเช็ค status == 4 ด้วย
            return status == 2 || status == 4;
          } else {
            return status == _selectedStatus;
          }
        });
        if (!hasStatus) return false;
      }
      // กรอง search
      if (_searchText.isNotEmpty) {
        final hasSearch = group.any((order) {
          final post = order['post'] ?? {};
          final restaurant = order['restaurant'] ?? {};
          final postName = (post['post_name'] ?? '').toString();
          final restaurantName =
              (restaurant['restaurants_name'] ?? '').toString();
          return postName.contains(_searchText) ||
              restaurantName.contains(_searchText);
        });
        if (!hasSearch) return false;
      }
      return true;
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('คำสั่งซื้อของฉัน'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(28),
                boxShadow: [
                  BoxShadow(
                    color: Colors.grey.withOpacity(0.13),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Row(
                children: [
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 14),
                    child: Icon(Icons.search, color: Colors.grey, size: 26),
                  ),
                  Expanded(
                    child: TextField(
                      controller: _searchController,
                      onChanged: (value) {
                        setState(() {
                          _searchText = value;
                        });
                      },
                      decoration: const InputDecoration(
                        hintText: 'ค้นหาชื่อ ร้านค้า หรือเมนู',
                        border: InputBorder.none,
                        isDense: true,
                      ),
                      style:
                          const TextStyle(fontSize: 16, color: Colors.black87),
                    ),
                  ),
                ],
              ),
            ),
          ),
          // Filter status buttons
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _buildStatusFilterButton(-1, 'ทั้งหมด'),
                  _buildStatusFilterButton(0, 'รอยืนยัน'),
                  _buildStatusFilterButton(1, 'ยืนยันแล้ว'),
                  _buildStatusFilterButton(2, 'ถูกยกเลิก'), // รวมสถานะ 4
                  _buildStatusFilterButton(3, 'เสร็จสมบูรณ์'),
                ],
              ),
            ),
          ),
          Expanded(
            child: _isLoadingOrders
                ? const Center(child: CircularProgressIndicator())
                : _errorOrderMessage != null
                    ? Center(
                        child: Text(
                          _errorOrderMessage!,
                          style:
                              const TextStyle(color: Colors.red, fontSize: 16),
                        ),
                      )
                    : filteredGroups.isEmpty
                        ? Center(
                            child: Text(
                              'ยังไม่มีข้อมูลคำสั่งซื้อ',
                              style: TextStyle(
                                  color: Colors.grey[600], fontSize: 16),
                            ),
                          )
                        : ListView.builder(
                            padding: const EdgeInsets.symmetric(
                                vertical: 12, horizontal: 12),
                            itemCount: filteredGroups.length,
                            itemBuilder: (context, index) {
                              final group = filteredGroups[index];
                              return _buildOrderGroupItem(group);
                            },
                          ),
          ),
        ],
      ),
      bottomNavigationBar: UserNavbar(
        userId: widget.userId,
        email: widget.email,
        currentIndex: 3,
      ),
    );
  }

  Widget _buildStatusFilterButton(int value, String label) {
    final bool selected = _selectedStatus == value;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: ChoiceChip(
        label: Text(label,
            style: TextStyle(
              color: selected ? Colors.white : Colors.orange,
              fontWeight: FontWeight.bold,
            )),
        selected: selected,
        selectedColor: Colors.orange,
        backgroundColor: Colors.white,
        onSelected: (_) {
          setState(() {
            _selectedStatus = value;
          });
        },
      ),
    );
  }

  // --- สร้าง widget สำหรับกลุ่ม order ---
  Widget _buildOrderGroupItem(List<Map<String, dynamic>> group) {
    final firstOrder = group.first;
    final orderInfo = firstOrder['order_info'] ?? {};
    final pickUpTime = orderInfo['pick_up_time']?.toString() ?? '';
    final oderDate = orderInfo['oder_date']?.toString() ?? '';
    final restaurantNames = group
        .map((order) => order['restaurant']?['restaurants_name'] ?? '')
        .toSet()
        .toList();
    final restaurantDisplay =
        restaurantNames.length == 1 ? restaurantNames.first : 'หลายร้าน';
    final menuNames =
        group.map((order) => order['post']?['post_name'] ?? '').toList();
    final menuDisplay = menuNames.join(', ');

    int status = group
        .map((order) =>
            int.tryParse(order['order_info']?['status']?.toString() ?? '0') ??
            0)
        .reduce((a, b) => a > b ? a : b);
    String statusText;
    Color statusColor;
    if (status == 0) {
      statusText = "รอยืนยัน";
      statusColor = Colors.orange;
    } else if (status == 1) {
      statusText = "ยืนยันแล้ว";
      statusColor = Colors.green;
    } else if (status == 2) {
      statusText = "ถูกยกเลิก";
      statusColor = Colors.red;
    } else if (status == 3) {
      statusText = "สำเร็จ";
      statusColor = Colors.green;
    } else {
      statusText = "ไม่รับอาหาร";
      statusColor = const Color.fromARGB(255, 249, 1, 1);
    }

    // รวมราคา
    double totalPrice = group.fold(0, (sum, order) {
      final post = order['post'] ?? {};
      final price = (post['price_special'] ?? 0);
      final qty = (order['order_info']?['post_quantity'] ?? 1);
      return sum +
          (price is int ? price : int.tryParse(price.toString()) ?? 0) *
              (qty is int ? qty : int.tryParse(qty.toString()) ?? 1);
    });

    // จำนวนรายการ
    int totalItems = group.fold(0, (sum, order) {
      final qty = (order['order_info']?['post_quantity'] ?? 1);
      return sum + (qty is int ? qty : int.tryParse(qty.toString()) ?? 1);
    });

    // เวลา
    String orderTime = "";
    if (oderDate.length >= 16) {
      try {
        DateTime dt;
        if (oderDate.contains('-')) {
          dt = DateTime.parse(oderDate);
        } else {
          final parts = oderDate.split(' ');
          final dateParts = parts[0].split('/');
          final timeParts =
              parts.length > 1 ? parts[1].split(':') : ['00', '00', '00'];
          dt = DateTime(
            int.parse(dateParts[2]),
            int.parse(dateParts[1]),
            int.parse(dateParts[0]),
            int.parse(timeParts[0]),
            int.parse(timeParts[1]),
            timeParts.length > 2 ? int.parse(timeParts[2]) : 0,
          );
        }
        orderTime =
            "${dt.hour.toString().padLeft(2, '0')} : ${dt.minute.toString().padLeft(2, '0')}";
      } catch (_) {}
    }

    // ภาพสินค้าแรก
    final firstPost = firstOrder['post'] ?? {};
    String imageUrl = '';
    if (firstPost['img_path'] != null &&
        firstPost['img_path'] is List &&
        (firstPost['img_path'] as List).isNotEmpty &&
        (firstPost['img_path'][0]['img_path'] != null)) {
      imageUrl = '${ApiConfig.baseUrl}${firstPost['img_path'][0]['img_path']}';
    }

    // ราคาปกติและราคาพิเศษของสินค้าแรก
    final priceNormal = (firstPost['price_normal'] ?? 0);
    final priceSpecial = (firstPost['price_special'] ?? 0);

    return GestureDetector(
      onTap: () async {
        // ส่ง ordersGroup ทั้งกลุ่มไปยังหน้ารายละเอียด
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => detail.OderUserScreen(
              order: firstOrder,
              userId: widget.userId,
              email: widget.email,
            ),
            settings: RouteSettings(arguments: {
              'ordersGroup': group, // ส่งกลุ่ม order ทั้งหมด
            }),
          ),
        );
        fetchOrders();
      },
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.07),
              blurRadius: 10,
              offset: const Offset(0, 2),
            ),
          ],
          border: Border.all(color: Colors.grey[200]!),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header ร้าน + สถานะ
              Row(
                children: [
                  Icon(Icons.store, color: Colors.grey[700], size: 20),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      restaurantDisplay,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                        color: Colors.black,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Text(
                    statusText,
                    style: TextStyle(
                      color: statusColor,
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              // --- แสดงรายการอาหารทั้งหมดในกลุ่ม (แนวตั้งต่อกัน) ---
              ...List.generate(group.length, (i) {
                final order = group[i];
                final post = order['post'] ?? {};
                final priceNormal = (post['price_normal'] ?? 0);
                final priceSpecial = (post['price_special'] ?? 0);
                final qty = order['order_info']?['post_quantity'] ?? 1;
                String imageUrl = '';
                if (post['img_path'] != null &&
                    post['img_path'] is List &&
                    (post['img_path'] as List).isNotEmpty &&
                    (post['img_path'][0]['img_path'] != null)) {
                  imageUrl =
                      '${ApiConfig.baseUrl}${post['img_path'][0]['img_path']}';
                }
                return Padding(
                  padding:
                      EdgeInsets.only(bottom: i < group.length - 1 ? 16 : 0),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 70,
                        height: 70,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(8),
                          color: Colors.grey[100],
                        ),
                        child: imageUrl.isNotEmpty
                            ? ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: Image.network(
                                  imageUrl,
                                  fit: BoxFit.cover,
                                  errorBuilder: (context, error, stackTrace) =>
                                      Container(
                                    color: Colors.grey[200],
                                    child: Icon(Icons.fastfood,
                                        color: Colors.grey[400], size: 32),
                                  ),
                                ),
                              )
                            : Icon(Icons.fastfood,
                                color: Colors.grey[400], size: 32),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              post['post_name'] ?? '',
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: Colors.black,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'x$qty',
                              style: TextStyle(
                                fontSize: 13,
                                color: Colors.grey[700],
                              ),
                            ),
                            const SizedBox(height: 2),
                            Row(
                              children: [
                                if (priceNormal != priceSpecial)
                                  Text(
                                    '฿$priceNormal',
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: Colors.grey[400],
                                      decoration: TextDecoration.lineThrough,
                                    ),
                                  ),
                                const SizedBox(width: 4),
                                Text(
                                  '฿$priceSpecial',
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.bold,
                                    color: Color.fromARGB(255, 13, 146, 20),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              }),
              const SizedBox(height: 10),
              // รวมราคาและจำนวน
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Text(
                    'อาหาร $totalItems รายการ',
                    style: const TextStyle(
                      fontSize: 15,
                      color: Colors.black87,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    '฿${totalPrice.toStringAsFixed(0)}',
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                      color: Colors.black,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
