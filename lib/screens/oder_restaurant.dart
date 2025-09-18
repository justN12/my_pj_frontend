import 'dart:convert';
import '../config/api_config.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../user_button/restaurant_navbar.dart'; // เปลี่ยนเป็น user_button
import 'oder_restaurant_detail.dart'; // นำเข้า screen รายละเอียดคำสั่งซื้อ

class OderRestaurantScreen extends StatefulWidget {
  final String restaurantId;
  final String email;

  const OderRestaurantScreen({
    Key? key,
    required this.restaurantId,
    required this.email,
  }) : super(key: key);

  @override
  State<OderRestaurantScreen> createState() => _OderRestaurantScreenState();
}

class _OderRestaurantScreenState extends State<OderRestaurantScreen> {
  List<Map<String, dynamic>> _orders = [];
  List<Map<String, dynamic>> _organizationOrders = [];
  List<Map<String, dynamic>> _filteredOrders = [];
  bool _isLoading = true;
  String? _errorMessage;
  String _selectedFilter = 'all'; // 'all', 'user', 'organization'
  String _selectedStatus = 'pending'; // 'pending', 'success', 'cancel'

  @override
  void initState() {
    super.initState();
    fetchOrders();
  }

  Future<void> fetchOrders() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    // ดึง order ของผู้ใช้
    final userUrl = Uri.parse(
      '${ApiConfig.baseUrl}${ApiConfig.orderUser}?restaurant_id=${widget.restaurantId}',
    );
    // ดึง order ขององค์กร
    final orgUrl = Uri.parse(
      '${ApiConfig.baseUrl}/oder_organizations.php?restaurant_id=${widget.restaurantId}',
    );

    try {
      final userResp = await http.get(userUrl, headers: ApiConfig.headers);
      final orgResp = await http.get(orgUrl, headers: ApiConfig.headers);

      List<Map<String, dynamic>> userOrders = [];
      List<Map<String, dynamic>> orgOrders = [];

      if (userResp.statusCode == 200) {
        final data = json.decode(userResp.body);
        if (data['success'] == true || data['data'] != null) {
          final List<dynamic> rawList = data['data'] ?? [];
          userOrders =
              rawList.map((e) => Map<String, dynamic>.from(e as Map)).toList();
        }
      }
      if (orgResp.statusCode == 200) {
        final data = json.decode(orgResp.body);
        if (data['success'] == true || data['data'] != null) {
          final List<dynamic> rawList = data['data'] ?? [];
          orgOrders =
              rawList.map((e) => Map<String, dynamic>.from(e as Map)).toList();
        }
      }

      setState(() {
        _orders = userOrders;
        _organizationOrders = orgOrders;
        _applyFilters();
        _isLoading = false;
        _errorMessage = null;
      });
    } catch (e) {
      setState(() {
        _isLoading = false;
        _errorMessage = "เกิดข้อผิดพลาดในการเชื่อมต่อ";
      });
    }
  }

  void _applyFilters() {
    List<Map<String, dynamic>> filtered = [];
    if (_selectedFilter == 'all') {
      filtered = [..._orders, ..._organizationOrders];
    } else if (_selectedFilter == 'user') {
      filtered = _orders;
    } else if (_selectedFilter == 'organization') {
      filtered = _organizationOrders;
    }

    // กรองตาม status
    filtered = filtered.where((order) {
      final orderInfo = order['order_info'] ?? {};
      final status = orderInfo['status'];
      final statusCp = orderInfo['status_cp'];
      if (_selectedStatus == 'pending') {
        return status == 0 || status == '0';
      } else if (_selectedStatus == 'success') {
        return (status == 1 || status == '1' || status == 3 || status == '3') &&
            statusCp != 1;
      } else if (_selectedStatus == 'complete') {
        return (status == 1 || status == '1' || status == 3 || status == '3') &&
            statusCp == 1;
      } else if (_selectedStatus == 'cancel') {
        return status == 2 || status == '2' || status == 4 || status == '4';
      }
      return true;
    }).toList();

    _filteredOrders = filtered;
  }

  void _filterOrders(String filter) {
    setState(() {
      _selectedFilter = filter;
      _applyFilters();
    });
  }

  void _filterStatus(String status) {
    setState(() {
      _selectedStatus = status;
      _applyFilters();
    });
  }

  Widget _buildFilterButtons() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          Expanded(
            child: _buildFilterButton(
              'all',
              'ทั้งหมด',
              Icons.all_inclusive_rounded,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _buildFilterButton(
              'user',
              'ผู้ใช้ทั่วไป',
              Icons.person_rounded,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _buildFilterButton(
              'organization',
              'องค์กร',
              Icons.business_rounded,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusFilterBar() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
            spreadRadius: 1,
          ),
        ],
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            _buildStatusFilterButton('pending', 'รอยืนยัน', Colors.amber[600]!),
            _buildStatusFilterButton(
                'success', 'ยืนยันสำเร็จ', Colors.blue[600]!),
            _buildStatusFilterButton(
                'complete', 'เสร็จสมบูรณ์', Colors.green[600]!),
            _buildStatusFilterButton('cancel', 'ถูกยกเลิก', Colors.red[400]!),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusFilterButton(String status, String label, Color color) {
    final isSelected = _selectedStatus == status;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: GestureDetector(
        onTap: () => _filterStatus(status),
        child: Container(
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
          margin: const EdgeInsets.all(2),
          decoration: BoxDecoration(
            color: isSelected ? color : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: color.withOpacity(0.3),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          child: Text(
            label,
            style: TextStyle(
              color: isSelected ? Colors.white : Colors.grey[600],
              fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
              fontSize: 13,
            ),
            textAlign: TextAlign.center,
          ),
        ),
      ),
    );
  }

  Widget _buildFilterButton(String filter, String label, IconData icon) {
    final isSelected = _selectedFilter == filter;
    return GestureDetector(
      onTap: () => _filterOrders(filter),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
        decoration: BoxDecoration(
          gradient: isSelected
              ? LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Colors.deepOrange[400]!,
                    Colors.deepOrange[600]!,
                  ],
                )
              : null,
          color: isSelected ? null : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? Colors.transparent : Colors.grey[300]!,
            width: 1,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(isSelected ? 0.15 : 0.05),
              blurRadius: isSelected ? 8 : 4,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 20,
              color: isSelected ? Colors.white : Colors.grey[600],
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                color: isSelected ? Colors.white : Colors.grey[700],
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // --- Group orders by order_nb และแยกตาม type (user/organization) ---
    Map<String, List<Map<String, dynamic>>> groupedOrders = {};
    for (var order in _filteredOrders) {
      final orderInfo = order['order_info'] ?? {};
      final orderNb = orderInfo['order_nb']?.toString() ?? '';
      final isOrganization = order['organization'] != null;

      // สร้าง key ที่รวม order_nb กับประเภท (user/organization)
      final groupKey = '${orderNb}_${isOrganization ? 'org' : 'user'}';

      if (orderNb.isEmpty) continue;
      groupedOrders.putIfAbsent(groupKey, () => []).add(order);
    }

    List<List<Map<String, dynamic>>> filteredGroups =
        groupedOrders.values.toList();

    return Scaffold(
      backgroundColor: Colors.grey[100],
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        flexibleSpace: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Colors.deepOrange[400]!,
                Colors.deepOrange[600]!,
              ],
            ),
          ),
        ),
        title: const Text(
          'ยืนยันคำสั่งซื้อ และ คำขอ',
          style: TextStyle(
            color: Colors.white,
            fontSize: 22,
            fontWeight: FontWeight.bold,
          ),
        ),
        iconTheme: const IconThemeData(color: Colors.white),
        automaticallyImplyLeading: false,
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(
                valueColor: AlwaysStoppedAnimation<Color>(Colors.deepOrange),
              ),
            )
          : _errorMessage != null
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.error_outline,
                        size: 64,
                        color: Colors.red[300],
                      ),
                      const SizedBox(height: 16),
                      Text(
                        _errorMessage!,
                        style: TextStyle(
                          color: Colors.red[600],
                          fontSize: 16,
                          fontWeight: FontWeight.w500,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                )
              : Column(
                  children: [
                    _buildFilterButtons(),
                    _buildStatusFilterBar(),
                    Expanded(
                      child: groupedOrders.isEmpty
                          ? Center(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.inbox_rounded,
                                    size: 80,
                                    color: Colors.grey[400],
                                  ),
                                  const SizedBox(height: 16),
                                  Text(
                                    _selectedFilter == 'all'
                                        ? 'ยังไม่มีข้อมูลคำสั่งซื้อ และ คำขอ'
                                        : _selectedFilter == 'user'
                                            ? 'ยังไม่มีคำสั่งซื้อจากผู้ใช้ทั่วไป'
                                            : 'ยังไม่มีคำขอจากองค์กร',
                                    style: TextStyle(
                                      color: Colors.grey[600],
                                      fontSize: 18,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            )
                          : ListView.builder(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 16, vertical: 8),
                              itemCount: filteredGroups.length,
                              itemBuilder: (context, index) {
                                final group = filteredGroups[index];
                                return _buildOrderGroupItem(group);
                              },
                            ),
                    ),
                  ],
                ),
      bottomNavigationBar: RestaurantNavbar(
        restaurantId: widget.restaurantId,
        email: widget.email,
        currentIndex: 3,
      ),
    );
  }

  Widget _buildOrderGroupItem(List<Map<String, dynamic>> group) {
    final firstOrder = group.first;
    final user = firstOrder['user'] ?? {};
    final organization = firstOrder['organization'] ?? {};
    final orderInfo = firstOrder['order_info'] ?? {};

    // สถานะ (ใช้สถานะสูงสุดในกลุ่ม)
    int maxStatus = group.map((order) {
      final status = order['order_info']?['status'];
      return int.tryParse(status?.toString() ?? '0') ?? 0;
    }).reduce((a, b) => a > b ? a : b);

    final statusCp = firstOrder['order_info']?['status_cp'];
    String statusText = "รอดำเนินการ";
    Color statusColor = Colors.amber[600]!;
    Color statusBgColor = Colors.amber[50]!;

    if (maxStatus == 0) {
      statusText = "รอยืนยัน";
      statusColor = Colors.amber[600]!;
      statusBgColor = Colors.amber[50]!;
    } else if ((maxStatus == 1 || maxStatus == 3) && statusCp == 1) {
      statusText = "เสร็จสมบูรณ์";
      statusColor = Colors.green[600]!;
      statusBgColor = Colors.green[50]!;
    } else if (maxStatus == 1 || maxStatus == 3) {
      statusText = "ยืนยันสำเร็จ";
      statusColor = Colors.blue[600]!;
      statusBgColor = Colors.green[50]!;
    } else if (maxStatus == 2) {
      statusText = "ถูกยกเลิก";
      statusColor = Colors.red[400]!;
      statusBgColor = Colors.red[50]!;
    } else if (maxStatus == 4) {
      statusText = "ไม่เข้ารับอาหาร";
      statusColor = Colors.red[600]!;
      statusBgColor = Colors.red[50]!;
    }

    // เวลา
    String orderTime = "";
    final oderDate = orderInfo['oder_date']?.toString();
    if (oderDate != null && oderDate.length >= 16) {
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
            "${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}";
      } catch (_) {}
    }

    // เช็คประเภท (คำขอ/คำสั่งซื้อ) - เช็คทุกรายการในกลุ่ม
    final bool hasAllFree = group.any((order) {
      final post = order['post'] ?? {};
      final priceSpecial = post['price_special'];
      return priceSpecial == 0 || priceSpecial == '0';
    });
    final bool hasPaid = group.any((order) {
      final post = order['post'] ?? {};
      final priceSpecial = post['price_special'];
      return priceSpecial != 0 && priceSpecial != '0';
    });

    String orderTypeText;
    Color typeColor;
    IconData typeIcon;

    if (hasAllFree && hasPaid) {
      orderTypeText = 'คำสั่งซื้อ และ คำขอ';
      typeColor = Colors.purple[600]!;
      typeIcon = Icons.receipt_long_rounded;
    } else if (hasAllFree) {
      orderTypeText = 'คำขอ';
      typeColor = Colors.green[600]!;
      typeIcon = Icons.volunteer_activism_rounded;
    } else {
      orderTypeText = 'คำสั่งซื้อ';
      typeColor = Colors.blue[600]!;
      typeIcon = Icons.shopping_cart_rounded;
    }

    // รวมราคาและจำนวน
    double totalPrice = group.fold(0, (sum, order) {
      final post = order['post'] ?? {};
      final price = (post['price_special'] ?? 0);
      final qty = (order['order_info']?['post_quantity'] ?? 1);
      return sum +
          (price is int ? price : int.tryParse(price.toString()) ?? 0) *
              (qty is int ? qty : int.tryParse(qty.toString()) ?? 1);
    });

    int totalItems = group.fold(0, (sum, order) {
      final qty = (order['order_info']?['post_quantity'] ?? 1);
      return sum + (qty is int ? qty : int.tryParse(qty.toString()) ?? 1);
    });

    return InkWell(
        onTap: () async {
          final result = await Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => OderRestaurantDetailScreen(
                order: firstOrder,
                restaurantId: widget.restaurantId,
                email: widget.email,
              ),
            ),
          );
          if (result == 'complete') {
            setState(() {
              _selectedStatus = 'complete';
            });
            await fetchOrders();
          } else if (result == true) {
            fetchOrders();
          }
        },
        borderRadius: BorderRadius.circular(16),
        child: Container(
          margin: const EdgeInsets.only(bottom: 16),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Colors.white,
                Colors.grey[50]!,
              ],
            ),
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.08),
                blurRadius: 15,
                offset: const Offset(0, 5),
                spreadRadius: 1,
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header row with type and status
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: typeColor.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            typeIcon,
                            size: 16,
                            color: typeColor,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            orderTypeText,
                            style: TextStyle(
                              color: typeColor,
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: statusBgColor,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        statusText,
                        style: TextStyle(
                          color: statusColor,
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                // ผู้สั่ง
                Row(
                  children: [
                    Icon(
                      organization.isNotEmpty
                          ? Icons.business_rounded
                          : Icons.person_rounded,
                      size: 16,
                      color: Colors.grey[600],
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        organization.isNotEmpty
                            ? 'องค์กร ${organization['organizations_name'] ?? ''}'
                            : 'โดย ${user['user_name'] ?? ''} ${user['user_surname'] ?? ''}',
                        style: TextStyle(
                          fontSize: 14,
                          color: Colors.grey[700],
                          fontWeight: FontWeight.w500,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (orderTime.isNotEmpty) ...[
                      Icon(Icons.access_time_rounded,
                          size: 16, color: Colors.grey[600]),
                      const SizedBox(width: 4),
                      Text(
                        'สั่งซื้อเมื่อ $orderTime',
                        style: TextStyle(
                          fontSize: 13,
                          color: Colors.grey[600],
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 16),
                // --- แสดงรายการอาหารทั้งหมดในกลุ่ม (แนวตั้งต่อกัน) ---
                ...List.generate(group.length, (i) {
                  final order = group[i];
                  final post = order['post'] ?? {};
                  final foodName = post['post_name']?.toString() ?? '-';
                  final qty =
                      (order['order_info']?['post_quantity']?.toString() ??
                          '-');
                  final priceNormal = (post['price_normal'] ?? 0);
                  final priceSpecial = (post['price_special'] ?? 0);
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
                        EdgeInsets.only(bottom: i < group.length - 1 ? 12 : 0),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 60,
                          height: 60,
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
                                    errorBuilder:
                                        (context, error, stackTrace) =>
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
                                foodName,
                                style: const TextStyle(
                                  fontSize: 16,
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
                                        fontSize: 14,
                                        color: Colors.grey[400],
                                        decoration: TextDecoration.lineThrough,
                                      ),
                                    ),
                                  const SizedBox(width: 4),
                                  Text(
                                    priceSpecial == 0
                                        ? 'ฟรี'
                                        : '฿$priceSpecial',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                      color: priceSpecial == 0
                                          ? Colors.green
                                          : Color.fromARGB(255, 13, 146, 20),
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
                      totalPrice == 0
                          ? 'ฟรี'
                          : '฿${totalPrice.toStringAsFixed(0)}',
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
        ));
  }
}
