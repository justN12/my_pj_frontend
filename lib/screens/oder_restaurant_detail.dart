import 'dart:convert';
import 'oder_restaurant.dart';
import '../config/api_config.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

class OderRestaurantDetailScreen extends StatefulWidget {
  final Map<String, dynamic> order;
  final String restaurantId;
  final String email;

  const OderRestaurantDetailScreen({
    Key? key,
    required this.order,
    required this.restaurantId,
    required this.email,
  }) : super(key: key);

  @override
  State<OderRestaurantDetailScreen> createState() =>
      _OderRestaurantDetailScreenState();
}

class _OderRestaurantDetailScreenState
    extends State<OderRestaurantDetailScreen> {
  List<Map<String, dynamic>> ordersGroup = [];
  bool isLoading = true;
  bool isOrganizationOrder = false;

  @override
  void initState() {
    super.initState();
    _fetchOrderGroup();
  }

  Future<void> _fetchOrderGroup() async {
    try {
      final orderNb = widget.order['order_info']?['order_nb']?.toString() ?? '';
      // ตรวจสอบว่าเป็น order ขององค์กรหรือไม่
      isOrganizationOrder = widget.order['organization'] != null;

      if (orderNb.isEmpty) {
        setState(() {
          ordersGroup = [widget.order];
          isLoading = false;
        });
        return;
      }

      if (isOrganizationOrder) {
        // ดึงรายการคำขอขององค์กร
        final url = Uri.parse(
          '${ApiConfig.baseUrl}/oder_organizations.php?restaurant_id=${widget.restaurantId}',
        );
        final response = await http.get(url, headers: ApiConfig.headers);

        if (response.statusCode == 200) {
          final data = json.decode(response.body);
          if (data['success'] == true && data['data'] is List) {
            final List<dynamic> rawList = data['data'];
            final allOrders = rawList
                .map((e) => Map<String, dynamic>.from(e as Map))
                .toList();
            // กรองเฉพาะ order_nb เดียวกัน
            ordersGroup = allOrders.where((o) {
              final oOrderNb = o['order_info']?['order_nb']?.toString() ?? '';
              return oOrderNb == orderNb;
            }).toList();
            if (ordersGroup.isEmpty) ordersGroup = [widget.order];
          }
        }
      } else {
        // เดิม: ดึงรายการคำสั่งซื้อของผู้ใช้
        final url = Uri.parse(
          '${ApiConfig.baseUrl}${ApiConfig.orderUser}?restaurant_id=${widget.restaurantId}',
        );
        final response = await http.get(url, headers: ApiConfig.headers);

        if (response.statusCode == 200) {
          final data = json.decode(response.body);
          if (data['success'] == true) {
            final List<dynamic> rawList = data['data'] ?? [];
            final allOrders = rawList
                .map((e) => Map<String, dynamic>.from(e as Map))
                .toList();

            ordersGroup = allOrders.where((o) {
              final oOrderNb = o['order_info']?['order_nb']?.toString() ?? '';
              return oOrderNb == orderNb;
            }).toList();

            if (ordersGroup.isEmpty) ordersGroup = [widget.order];
          }
        }
      }
    } catch (e) {
      ordersGroup = [widget.order];
    }

    setState(() {
      isLoading = false;
    });
  }

  bool _isPickUpTimePassed(String pickUpTime) {
    if (pickUpTime.isEmpty || pickUpTime.length < 16) return false;
    try {
      DateTime pickUpDt;
      if (pickUpTime.contains('-')) {
        pickUpDt = DateTime.parse(pickUpTime);
      } else {
        final parts = pickUpTime.split(' ');
        final dateParts = parts[0].split('/');
        final timeParts =
            parts.length > 1 ? parts[1].split(':') : ['00', '00', '00'];
        pickUpDt = DateTime(
          int.parse(dateParts[2]),
          int.parse(dateParts[1]),
          int.parse(dateParts[0]),
          int.parse(timeParts[0]),
          int.parse(timeParts[1]),
          timeParts.length > 2 ? int.parse(timeParts[2]) : 0,
        );
      }
      return DateTime.now().isAfter(pickUpDt);
    } catch (_) {
      return false;
    }
  }

  Future<void> _updateStatusNotReceived({required bool isOrg}) async {
    bool allSuccess = true;
    String errorMessage = '';
    for (final order in ordersGroup) {
      final id = isOrg
          ? order['order_organizations_id']?.toString() ?? ''
          : order['order_user_id']?.toString() ?? '';
      if (id.isEmpty) continue;

      // --- รีสต็อก post_quantity กลับคืน ---
      final post = order['post'] ?? {};
      final postId = post['post_id']?.toString() ?? '';
      final orderQuantity = int.tryParse(
              order['order_info']?['post_quantity']?.toString() ?? '1') ??
          1;
      if (postId.isNotEmpty) {
        final postUrl =
            '${ApiConfig.baseUrl}${ApiConfig.getRestaurantPosts}?post_id=$postId';
        final postRes =
            await http.get(Uri.parse(postUrl), headers: ApiConfig.headers);
        if (postRes.statusCode == 200) {
          final postData = postRes.body.isNotEmpty ? postRes.body : '{}';
          final postJson = postData.startsWith('{') ? jsonDecode(postData) : {};
          if (postJson is Map &&
              postJson['data'] is List &&
              postJson['data'].isNotEmpty) {
            final postDetail = postJson['data'][0];
            final currentQuantity =
                int.tryParse(postDetail['post_quantity']?.toString() ?? '0') ??
                    0;
            final newQuantity = currentQuantity + orderQuantity;
            final updateUrl =
                '${ApiConfig.baseUrl}${ApiConfig.getRestaurantPosts}';
            await http.post(
              Uri.parse(updateUrl),
              headers: ApiConfig.headers,
              body: jsonEncode({
                "post_id": int.tryParse(postId) ?? postId,
                "post_quantity": newQuantity,
                "_method": "PUT"
              }),
            );
          }
        }
      }

      // --- อัพเดตสถานะไม่เข้ารับอาหาร ---
      final url = isOrg
          ? '${ApiConfig.baseUrl}/oder_organizations.php'
          : '${ApiConfig.baseUrl}/order_user.php';
      final response = await http.post(
        Uri.parse(url),
        headers: {"Content-Type": "application/json"},
        body: jsonEncode({
          isOrg ? "order_organizations_id" : "order_user_id":
              int.tryParse(id) ?? id,
          "status": 4,
          "_method": "PUT"
        }),
      );
      if (response.statusCode != 200) {
        allSuccess = false;
        errorMessage = 'เกิดข้อผิดพลาด';
        break;
      }
      try {
        final responseData = jsonDecode(response.body);
        if (responseData['success'] != true) {
          allSuccess = false;
          errorMessage = responseData['message'] ?? 'เกิดข้อผิดพลาด';
          break;
        }
      } catch (e) {
        allSuccess = false;
        errorMessage = 'เกิดข้อผิดพลาดในการประมวลผลข้อมูล';
        break;
      }
    }
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 16),
            Text(
              allSuccess
                  ? 'อัพเดตสถานะเป็นไม่เข้ารับอาหารและรีสต็อกแล้ว'
                  : errorMessage,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: Colors.black,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () {
                  Navigator.of(context, rootNavigator: true).pop();
                  Navigator.of(context).pushReplacement(
                    MaterialPageRoute(
                      builder: (context) => OderRestaurantScreen(
                        restaurantId: widget.restaurantId,
                        email: widget.email,
                      ),
                    ),
                  );
                },
                child: const Text('ตกลง',
                    style:
                        TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.green,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return Scaffold(
        appBar: AppBar(title: const Text('รายละเอียดคำสั่งซื้อ')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    // --- สำหรับ order ขององค์กร ---
    if (isOrganizationOrder) {
      final organization = widget.order['organization'] ?? {};
      final orderInfo = widget.order['order_info'] ?? {};
      final restaurant = widget.order['restaurant'] ?? {};

      // เวลาที่เข้ารับ
      String showTime = '';
      final pickUpTime = orderInfo['pick_up_time']?.toString() ?? '';
      if (pickUpTime.isNotEmpty && pickUpTime.length >= 16) {
        showTime = pickUpTime.substring(11, 16);
      }

      // รวมจำนวน
      int totalItems = ordersGroup.fold(0, (sum, order) {
        final qty = (order['order_info']?['post_quantity'] ?? 1);
        return sum + (qty is int ? qty : int.tryParse(qty.toString()) ?? 1);
      });

      // รวม saved waste
      double totalSavedWaste = ordersGroup.fold(0.0, (sum, o) {
        final post = o['post'] ?? {};
        final qty = (o['order_info']?['post_quantity'] ?? 1);
        final savedWaste =
            double.tryParse(post['saved_waste']?.toString() ?? '0') ?? 0.0;
        final quantity = qty is int ? qty : int.tryParse(qty.toString()) ?? 1;
        return sum + (savedWaste * quantity);
      });

      // สถานะ
      final status = orderInfo['status'];
      final statusCp = orderInfo['status_cp'];
      String statusText = 'รอการยืนยัน';
      Color statusColor = Colors.orange;
      IconData statusIcon = Icons.calendar_month;
      if (status == 0 || status == '0') {
        statusText = 'รอการยืนยัน';
        statusColor = Colors.orange;
        statusIcon = Icons.calendar_month;
      } else if ((status == 1 || status == '1') && statusCp == 1) {
        statusText = 'เสร็จสมบูรณ์';
        statusColor = Colors.green;
        statusIcon = Icons.verified;
      } else if (status == 1 || status == '1') {
        statusText = 'ยืนยันสำเร็จ';
        statusColor = Colors.blue;
        statusIcon = Icons.check_circle;
      } else if (status == 3 || status == '3') {
        statusText = 'เสร็จสมบูรณ์';
        statusColor = Colors.green;
        statusIcon = Icons.verified;
      } else if (status == 2 || status == '2') {
        statusText = 'ถูกยกเลิก';
        statusColor = Colors.red;
        statusIcon = Icons.cancel;
      } else if (status == 4 || status == '4') {
        statusText = 'ไม่เข้ารับอาหาร';
        statusColor = Colors.red;
        statusIcon = Icons.block;
      }

      // รวมราคา
      double totalPrice = ordersGroup.fold(0, (sum, order) {
        final post = order['post'] ?? {};
        final price = (post['price_special'] ?? 0);
        final qty = (order['order_info']?['post_quantity'] ?? 1);
        return sum +
            (price is int ? price : int.tryParse(price.toString()) ?? 0) *
                (qty is int ? qty : int.tryParse(qty.toString()) ?? 1);
      });

      // หมายเหตุ
      final note = orderInfo['ps']?.toString() ?? 'ไม่มี';

      // --- UI ---
      return Scaffold(
          backgroundColor: Colors.grey[50],
          appBar: AppBar(
            title: const Text('รายละเอียดคำขอองค์กร',
                style: TextStyle(color: Colors.black)),
            backgroundColor: Colors.white,
            foregroundColor: Colors.black,
            elevation: 0,
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: 18, top: 18),
                child: GestureDetector(
                  onTap: () {
                    Navigator.pop(context);
                  },
                  child: Text(
                    'เสร็จสิ้น',
                    style: TextStyle(
                      color: Colors.green[600],
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                ),
              ),
            ],
          ),
          body: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 0, vertical: 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // โปรไฟล์องค์กร
                  Padding(
                    padding: const EdgeInsets.only(
                        top: 12, left: 24, right: 24, bottom: 0),
                    child: Row(
                      children: [
                        Container(
                          width: 56,
                          height: 56,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.grey[200],
                            border: Border.all(color: Colors.white, width: 2),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(0.08),
                                blurRadius: 8,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: organization['image_url'] != null
                              ? ClipOval(
                                  child: Image.network(
                                    ApiConfig.baseUrl +
                                        organization['image_url'],
                                    fit: BoxFit.cover,
                                    width: 56,
                                    height: 56,
                                    errorBuilder: (_, __, ___) => Icon(
                                        Icons.business,
                                        color: Colors.grey[400],
                                        size: 36),
                                  ),
                                )
                              : Icon(Icons.business,
                                  color: Colors.grey[400], size: 36),
                        ),
                        const SizedBox(width: 14),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'จากองค์กร',
                              style: TextStyle(
                                  fontSize: 15, color: Colors.black54),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              organization['organizations_name'] ?? '-',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 20,
                                color: Colors.black,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  // กล่องรายละเอียด
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    child: Container(
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(18),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.08),
                            blurRadius: 10,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                            vertical: 22, horizontal: 18),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'สถานะ',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                                color: Colors.black,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Icon(statusIcon, color: statusColor, size: 32),
                                const SizedBox(width: 10),
                                Text(
                                  statusText,
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 18,
                                    color: statusColor,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 18),
                            // --- แสดงรายการอาหารทั้งหมดในกลุ่ม (แนวตั้งต่อกัน) ---
                            ...ordersGroup.map((order) {
                              final post = order['post'] ?? {};
                              final foodName =
                                  post['post_name']?.toString() ?? '-';
                              final qty = (order['order_info']?['post_quantity']
                                      ?.toString() ??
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
                                padding: const EdgeInsets.only(bottom: 12),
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
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                              child: Image.network(
                                                imageUrl,
                                                fit: BoxFit.cover,
                                                errorBuilder: (context, error,
                                                        stackTrace) =>
                                                    Container(
                                                  color: Colors.grey[200],
                                                  child: Icon(Icons.fastfood,
                                                      color: Colors.grey[400],
                                                      size: 32),
                                                ),
                                              ),
                                            )
                                          : Icon(Icons.fastfood,
                                              color: Colors.grey[400],
                                              size: 32),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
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
                                                    decoration: TextDecoration
                                                        .lineThrough,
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
                                                      : Color.fromARGB(
                                                          255, 13, 146, 20),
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
                            }).toList(),
                            // ปริมาณขยะอาหารที่ลด
                            _buildDetailRow('ปริมาณขยะอาหารที่ลด',
                                '${totalSavedWaste.toStringAsFixed(2)} กก.',
                                bold: true),
                            // วันเวลาหมดอายุ
                            _buildDetailRow(
                              'วันเวลาหมดอายุ',
                              (() {
                                final post = ordersGroup.isNotEmpty
                                    ? ordersGroup[0]['post'] ?? {}
                                    : {};
                                final expireDate =
                                    post['expiration_date']?.toString() ?? '';
                                String expireShow = '';
                                if (expireDate.isNotEmpty &&
                                    expireDate.length >= 16) {
                                  try {
                                    DateTime dt;
                                    if (expireDate.contains('-')) {
                                      dt = DateTime.parse(expireDate);
                                    } else {
                                      final parts = expireDate.split(' ');
                                      final dateParts = parts[0].split('/');
                                      final timeParts = parts.length > 1
                                          ? parts[1].split(':')
                                          : ['00', '00', '00'];
                                      dt = DateTime(
                                        int.parse(dateParts[2]),
                                        int.parse(dateParts[1]),
                                        int.parse(dateParts[0]),
                                        int.parse(timeParts[0]),
                                        int.parse(timeParts[1]),
                                        timeParts.length > 2
                                            ? int.parse(timeParts[2])
                                            : 0,
                                      );
                                    }
                                    final thaiMonths = [
                                      '',
                                      'ม.ค.',
                                      'ก.พ.',
                                      'มี.ค.',
                                      'เม.ย.',
                                      'พ.ค.',
                                      'มิ.ย.',
                                      'ก.ค.',
                                      'ส.ค.',
                                      'ก.ย.',
                                      'ต.ค.',
                                      'พ.ย.',
                                      'ธ.ค.'
                                    ];
                                    final day = dt.day;
                                    final month = thaiMonths[dt.month];
                                    final year = dt.year + 543;
                                    final hour =
                                        dt.hour.toString().padLeft(2, '0');
                                    final min =
                                        dt.minute.toString().padLeft(2, '0');
                                    expireShow =
                                        '$day $month $year $hour:$min น.';
                                  } catch (_) {
                                    expireShow = expireDate;
                                  }
                                }
                                return expireShow;
                              })(),
                              bold: true,
                            ),
                            // เวลาที่เข้ารับ
                            _buildDetailRow('เวลาที่เข้ารับ', showTime,
                                bold: true),
                            // วันเวลาทำรายการเสร็จสมบูรณ์ (เฉพาะสถานะเสร็จสมบูรณ์)
                            if (status == 3 || status == '3')
                              _buildDetailRow(
                                'เสร็จสมบูรณ์',
                                (() {
                                  final completeDate =
                                      orderInfo['oder_complete_date']
                                              ?.toString() ??
                                          '';
                                  if (completeDate.isEmpty) return '-';
                                  try {
                                    DateTime dt;
                                    if (completeDate.contains('-')) {
                                      dt = DateTime.parse(completeDate);
                                    } else {
                                      final parts = completeDate.split(' ');
                                      final dateParts = parts[0].split('/');
                                      final timeParts = parts.length > 1
                                          ? parts[1].split(':')
                                          : ['00', '00', '00'];
                                      dt = DateTime(
                                        int.parse(dateParts[2]),
                                        int.parse(dateParts[1]),
                                        int.parse(dateParts[0]),
                                        int.parse(timeParts[0]),
                                        int.parse(timeParts[1]),
                                        timeParts.length > 2
                                            ? int.parse(timeParts[2])
                                            : 0,
                                      );
                                    }
                                    final thaiMonths = [
                                      '',
                                      'ม.ค.',
                                      'ก.พ.',
                                      'มี.ค.',
                                      'เม.ย.',
                                      'พ.ค.',
                                      'มิ.ย.',
                                      'ก.ค.',
                                      'ส.ค.',
                                      'ก.ย.',
                                      'ต.ค.',
                                      'พ.ย.',
                                      'ธ.ค.'
                                    ];
                                    final day = dt.day;
                                    final month = thaiMonths[dt.month];
                                    final year = dt.year + 543;
                                    final hour =
                                        dt.hour.toString().padLeft(2, '0');
                                    final min =
                                        dt.minute.toString().padLeft(2, '0');
                                    return '$day $month $year $hour:$min น.';
                                  } catch (_) {
                                    return completeDate;
                                  }
                                })(),
                                bold: true,
                                color: Colors.green[700],
                              ),
                            const SizedBox(height: 10),
                            // รวมราคาและจำนวน
                            Row(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                Text(
                                  'อาหาร $totalItems รายการ',
                                  style: const TextStyle(
                                      fontSize: 15, color: Colors.black87),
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
                            const SizedBox(height: 18),
                            // เฉพาะสถานะรอการยืนยันเท่านั้นที่แสดงปุ่ม
                            if (status == 0 || status == '0') ...[
                              Row(
                                children: [
                                  Expanded(
                                    child: ElevatedButton(
                                      onPressed: () async {
                                        // ยืนยันคำขอขององค์กร (อัพเดต status = 1)
                                        bool allSuccess = true;
                                        String errorMessage = '';
                                        for (final order in ordersGroup) {
                                          final orderOrgId =
                                              order['order_organizations_id']
                                                      ?.toString() ??
                                                  '';
                                          if (orderOrgId.isEmpty) continue;
                                          final post = order['post'] ?? {};
                                          final postId =
                                              post['post_id']?.toString() ?? '';
                                          final orderQuantity = int.tryParse(
                                                  order['order_info']
                                                              ?['post_quantity']
                                                          ?.toString() ??
                                                      '1') ??
                                              1;
                                          // เช็คและอัพเดต post_quantity
                                          final postUrl =
                                              '${ApiConfig.baseUrl}${ApiConfig.getRestaurantPosts}?post_id=$postId';
                                          final postRes = await http.get(
                                              Uri.parse(postUrl),
                                              headers: ApiConfig.headers);
                                          int newQuantity = 0;
                                          bool isFoodOut = false;
                                          bool isOverOrder = false;
                                          if (postRes.statusCode == 200) {
                                            final postData =
                                                postRes.body.isNotEmpty
                                                    ? postRes.body
                                                    : '{}';
                                            final postJson =
                                                postData.startsWith('{')
                                                    ? jsonDecode(postData)
                                                    : {};
                                            if (postJson is Map &&
                                                postJson['data'] is List &&
                                                postJson['data'].isNotEmpty) {
                                              final postDetail =
                                                  postJson['data'][0];
                                              final currentQuantity =
                                                  int.tryParse(postDetail[
                                                                  'post_quantity']
                                                              ?.toString() ??
                                                          '0') ??
                                                      0;
                                              newQuantity = currentQuantity -
                                                  orderQuantity;
                                              if (orderQuantity >
                                                  currentQuantity) {
                                                isOverOrder = true;
                                              }
                                              if (newQuantity < 0) {
                                                isFoodOut = true;
                                                newQuantity = 0;
                                              }
                                              // อัพเดต post_quantity
                                              final updateUrl =
                                                  '${ApiConfig.baseUrl}${ApiConfig.getRestaurantPosts}';
                                              await http.post(
                                                Uri.parse(updateUrl),
                                                headers: ApiConfig.headers,
                                                body: jsonEncode({
                                                  "post_id":
                                                      int.tryParse(postId) ??
                                                          postId,
                                                  "post_quantity": newQuantity,
                                                  "_method": "PUT"
                                                }),
                                              );
                                            }
                                          }
                                          if (isOverOrder || isFoodOut) {
                                            allSuccess = false;
                                            errorMessage = isOverOrder
                                                ? 'จำนวนในรายการเกินกว่าจำนวนที่มี'
                                                : 'อาหารหมด';
                                            break;
                                          }
                                          // อัพเดตสถานะ order_organization เป็น status = 1
                                          final url =
                                              '${ApiConfig.baseUrl}/oder_organizations.php';
                                          final response = await http.post(
                                            Uri.parse(url),
                                            headers: {
                                              "Content-Type": "application/json"
                                            },
                                            body: jsonEncode({
                                              "order_organizations_id":
                                                  int.tryParse(orderOrgId) ??
                                                      orderOrgId,
                                              "status": 1,
                                              "_method": "PUT"
                                            }),
                                          );

                                          print(
                                              'Update response status: ${response.statusCode}');
                                          print(
                                              'Update response body: ${response.body}');

                                          if (response.statusCode != 200) {
                                            allSuccess = false;
                                            errorMessage =
                                                'เกิดข้อผิดพลาดในการยืนยัน';
                                            break;
                                          }

                                          // เช็คว่า API response เป็น success หรือไม่
                                          try {
                                            final responseData =
                                                jsonDecode(response.body);
                                            if (responseData['success'] !=
                                                true) {
                                              allSuccess = false;
                                              errorMessage = responseData[
                                                      'message'] ??
                                                  'เกิดข้อผิดพลาดในการยืนยัน';
                                              break;
                                            }
                                          } catch (e) {
                                            allSuccess = false;
                                            errorMessage =
                                                'เกิดข้อผิดพลาดในการประมวลผลข้อมูล';
                                            break;
                                          }
                                        }
                                        if (!allSuccess) {
                                          showDialog(
                                              context: context,
                                              builder: (context) => AlertDialog(
                                                    shape:
                                                        RoundedRectangleBorder(
                                                            borderRadius:
                                                                BorderRadius
                                                                    .circular(
                                                                        16)),
                                                    content: Column(
                                                      mainAxisSize:
                                                          MainAxisSize.min,
                                                      children: [
                                                        const SizedBox(
                                                            height: 16),
                                                        Text(
                                                          errorMessage,
                                                          style: TextStyle(
                                                            fontSize: 16,
                                                            color:
                                                                Colors.red[600],
                                                            fontWeight:
                                                                FontWeight.bold,
                                                          ),
                                                          textAlign:
                                                              TextAlign.center,
                                                        ),
                                                        const SizedBox(
                                                            height: 24),
                                                        SizedBox(
                                                          width:
                                                              double.infinity,
                                                          child: ElevatedButton(
                                                            onPressed: () {
                                                              Navigator.of(
                                                                      context,
                                                                      rootNavigator:
                                                                          true)
                                                                  .pop();
                                                              if (errorMessage ==
                                                                  'อาหารหมด') {
                                                                Navigator.of(
                                                                        context)
                                                                    .pop(true);
                                                              }
                                                            },
                                                            child: const Text(
                                                                'ตกลง',
                                                                style: TextStyle(
                                                                    fontSize:
                                                                        16,
                                                                    fontWeight:
                                                                        FontWeight
                                                                            .bold)),
                                                            style:
                                                                ElevatedButton
                                                                    .styleFrom(
                                                              backgroundColor:
                                                                  Colors.green,
                                                              foregroundColor:
                                                                  Colors.white,
                                                              padding:
                                                                  const EdgeInsets
                                                                      .symmetric(
                                                                      vertical:
                                                                          14),
                                                              shape: RoundedRectangleBorder(
                                                                  borderRadius:
                                                                      BorderRadius
                                                                          .circular(
                                                                              12)),
                                                            ),
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                  ));
                                          return;
                                        }
                                        showDialog(
                                            context: context,
                                            builder: (context) => AlertDialog(
                                                  shape: RoundedRectangleBorder(
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                              16)),
                                                  content: Column(
                                                    mainAxisSize:
                                                        MainAxisSize.min,
                                                    children: [
                                                      const SizedBox(
                                                          height: 16),
                                                      Text(
                                                        'ยืนยันคำขอแล้ว',
                                                        style: const TextStyle(
                                                          fontSize: 18,
                                                          fontWeight:
                                                              FontWeight.w600,
                                                          color: Colors.black,
                                                        ),
                                                        textAlign:
                                                            TextAlign.center,
                                                      ),
                                                      const SizedBox(
                                                          height: 24),
                                                      SizedBox(
                                                        width: double.infinity,
                                                        child: ElevatedButton(
                                                          onPressed: () {
                                                            Navigator.of(
                                                                    context,
                                                                    rootNavigator:
                                                                        true)
                                                                .pop();
                                                            Navigator.of(
                                                                    context)
                                                                .pushReplacement(
                                                              MaterialPageRoute(
                                                                builder:
                                                                    (context) =>
                                                                        OderRestaurantScreen(
                                                                  restaurantId:
                                                                      widget
                                                                          .restaurantId,
                                                                  email: widget
                                                                      .email,
                                                                ),
                                                              ),
                                                            );
                                                          },
                                                          child: const Text(
                                                              'ตกลง',
                                                              style: TextStyle(
                                                                  fontSize: 16,
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .bold)),
                                                          style: ElevatedButton
                                                              .styleFrom(
                                                            backgroundColor:
                                                                Colors.green,
                                                            foregroundColor:
                                                                Colors.white,
                                                            padding:
                                                                const EdgeInsets
                                                                    .symmetric(
                                                                    vertical:
                                                                        14),
                                                            shape: RoundedRectangleBorder(
                                                                borderRadius:
                                                                    BorderRadius
                                                                        .circular(
                                                                            12)),
                                                          ),
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ));
                                      },
                                      child: const Text('ยืนยัน',
                                          style: TextStyle(
                                              fontSize: 16,
                                              fontWeight: FontWeight.bold)),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: Colors.green[600],
                                        foregroundColor: Colors.white,
                                        padding: const EdgeInsets.symmetric(
                                            vertical: 14),
                                        shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(12)),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: ElevatedButton(
                                      onPressed: () async {
                                        // ยกเลิกคำขอขององค์กร (อัพเดต status = 2)
                                        String cancelNote = '';
                                        await showDialog(
                                          context: context,
                                          builder: (context) {
                                            return AlertDialog(
                                              shape: RoundedRectangleBorder(
                                                  borderRadius:
                                                      BorderRadius.circular(
                                                          16)),
                                              title: const Text(
                                                  'กรุณากรอกหมายเหตุ'),
                                              content: TextField(
                                                autofocus: true,
                                                maxLines: 3,
                                                decoration:
                                                    const InputDecoration(
                                                  hintText:
                                                      'ระบุเหตุผลในการยกเลิก',
                                                  border: OutlineInputBorder(),
                                                ),
                                                onChanged: (value) {
                                                  cancelNote = value;
                                                },
                                              ),
                                              actions: [
                                                TextButton(
                                                  onPressed: () =>
                                                      Navigator.of(context)
                                                          .pop(),
                                                  child: const Text('ยกเลิก'),
                                                ),
                                                ElevatedButton(
                                                  onPressed: () {
                                                    if (cancelNote
                                                        .trim()
                                                        .isEmpty) return;
                                                    Navigator.of(context).pop();
                                                  },
                                                  child: const Text('ยืนยัน'),
                                                ),
                                              ],
                                            );
                                          },
                                        );
                                        if (cancelNote.trim().isEmpty) return;
                                        bool allSuccess = true;
                                        for (final order in ordersGroup) {
                                          final orderOrgId =
                                              order['order_organizations_id']
                                                      ?.toString() ??
                                                  '';
                                          if (orderOrgId.isEmpty) continue;
                                          final url =
                                              '${ApiConfig.baseUrl}/oder_organizations.php';
                                          final response = await http.post(
                                            Uri.parse(url),
                                            headers: {
                                              'Content-Type': 'application/json'
                                            },
                                            body: jsonEncode({
                                              "order_organizations_id":
                                                  int.tryParse(orderOrgId) ??
                                                      orderOrgId,
                                              "status": 2,
                                              "ps": cancelNote,
                                              "_method": "PUT"
                                            }),
                                          );

                                          if (response.statusCode != 200) {
                                            allSuccess = false;
                                            break;
                                          }

                                          // เช็คว่า API response เป็น success หรือไม่
                                          try {
                                            final responseData =
                                                jsonDecode(response.body);
                                            if (responseData['success'] !=
                                                true) {
                                              allSuccess = false;
                                              break;
                                            }
                                          } catch (e) {
                                            allSuccess = false;
                                            break;
                                          }
                                        }
                                        showDialog(
                                          context: context,
                                          builder: (context) => AlertDialog(
                                            shape: RoundedRectangleBorder(
                                                borderRadius:
                                                    BorderRadius.circular(16)),
                                            content: Column(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                const SizedBox(height: 16),
                                                Text(
                                                  allSuccess
                                                      ? 'ยกเลิกคำขอแล้ว'
                                                      : 'เกิดข้อผิดพลาดในการยกเลิก',
                                                  style: const TextStyle(
                                                    fontSize: 18,
                                                    fontWeight: FontWeight.w600,
                                                    color: Colors.black,
                                                  ),
                                                  textAlign: TextAlign.center,
                                                ),
                                                const SizedBox(height: 24),
                                                SizedBox(
                                                  width: double.infinity,
                                                  child: ElevatedButton(
                                                    onPressed: () {
                                                      Navigator.of(context,
                                                              rootNavigator:
                                                                  true)
                                                          .pop();
                                                      Navigator.of(context)
                                                          .pop(true);
                                                    },
                                                    child: const Text('ตกลง',
                                                        style: TextStyle(
                                                            fontSize: 16,
                                                            fontWeight:
                                                                FontWeight
                                                                    .bold)),
                                                    style: ElevatedButton
                                                        .styleFrom(
                                                      backgroundColor:
                                                          Colors.green,
                                                      foregroundColor:
                                                          Colors.white,
                                                      padding: const EdgeInsets
                                                          .symmetric(
                                                          vertical: 14),
                                                      shape:
                                                          RoundedRectangleBorder(
                                                              borderRadius:
                                                                  BorderRadius
                                                                      .circular(
                                                                          12)),
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        );
                                      },
                                      child: const Text('ยกเลิก',
                                          style: TextStyle(
                                              fontSize: 16,
                                              fontWeight: FontWeight.bold)),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: Colors.red[600],
                                        foregroundColor: Colors.white,
                                        padding: const EdgeInsets.symmetric(
                                            vertical: 14),
                                        shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(12)),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                            // ปุ่ม "เสร็จสมบูรณ์" เฉพาะสถานะยืนยันสำเร็จ (status == 1)
                            if ((status == 1 || status == '1') &&
                                statusCp != 1) ...[
                              Row(
                                children: [
                                  Expanded(
                                    child: ElevatedButton(
                                      onPressed: () async {
                                        // อัพเดตสถานะเป็นเสร็จสมบูรณ์ (status = 3, status_cp = 1, oder_complete_date = now)
                                        bool allSuccess = true;
                                        String nowDateTime = DateTime.now()
                                            .toString()
                                            .substring(0, 19);
                                        for (final order in ordersGroup) {
                                          final orderOrgId =
                                              order['order_organizations_id']
                                                      ?.toString() ??
                                                  '';
                                          if (orderOrgId.isEmpty) continue;
                                          final url =
                                              '${ApiConfig.baseUrl}/oder_organizations.php';
                                          final response = await http.post(
                                            Uri.parse(url),
                                            headers: {
                                              "Content-Type": "application/json"
                                            },
                                            body: jsonEncode({
                                              "order_organizations_id":
                                                  int.tryParse(orderOrgId) ??
                                                      orderOrgId,
                                              "status": 3,
                                              "status_cp": 1,
                                              "oder_complete_date": nowDateTime,
                                              "_method": "PUT"
                                            }),
                                          );
                                          if (response.statusCode != 200) {
                                            allSuccess = false;
                                            break;
                                          }
                                          try {
                                            final responseData =
                                                jsonDecode(response.body);
                                            if (responseData['success'] !=
                                                true) {
                                              allSuccess = false;
                                              break;
                                            }
                                          } catch (e) {
                                            allSuccess = false;
                                            break;
                                          }
                                        }
                                        showDialog(
                                          context: context,
                                          builder: (context) => AlertDialog(
                                            shape: RoundedRectangleBorder(
                                                borderRadius:
                                                    BorderRadius.circular(16)),
                                            content: Column(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                const SizedBox(height: 16),
                                                Text(
                                                  allSuccess
                                                      ? 'เสร็จสมบูรณ์แล้ว'
                                                      : 'เกิดข้อผิดพลาด',
                                                  style: const TextStyle(
                                                    fontSize: 18,
                                                    fontWeight: FontWeight.w600,
                                                    color: Colors.black,
                                                  ),
                                                  textAlign: TextAlign.center,
                                                ),
                                                const SizedBox(height: 24),
                                                SizedBox(
                                                  width: double.infinity,
                                                  child: ElevatedButton(
                                                    onPressed: () {
                                                      Navigator.of(context,
                                                              rootNavigator:
                                                                  true)
                                                          .pop();
                                                      Navigator.of(context)
                                                          .pushReplacement(
                                                        MaterialPageRoute(
                                                          builder: (context) =>
                                                              OderRestaurantScreen(
                                                            restaurantId: widget
                                                                .restaurantId,
                                                            email: widget.email,
                                                          ),
                                                        ),
                                                      );
                                                    },
                                                    child: const Text('ตกลง',
                                                        style: TextStyle(
                                                            fontSize: 16,
                                                            fontWeight:
                                                                FontWeight
                                                                    .bold)),
                                                    style: ElevatedButton
                                                        .styleFrom(
                                                      backgroundColor:
                                                          Colors.green,
                                                      foregroundColor:
                                                          Colors.white,
                                                      padding: const EdgeInsets
                                                          .symmetric(
                                                          vertical: 14),
                                                      shape:
                                                          RoundedRectangleBorder(
                                                              borderRadius:
                                                                  BorderRadius
                                                                      .circular(
                                                                          12)),
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        );
                                      },
                                      child: const Text('เสร็จสมบูรณ์',
                                          style: TextStyle(
                                              fontSize: 16,
                                              fontWeight: FontWeight.bold)),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: Colors.green[700],
                                        foregroundColor: Colors.white,
                                        padding: const EdgeInsets.symmetric(
                                            vertical: 14),
                                        shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(12)),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              // ปุ่ม "ไม่เข้ารับอาหาร" เฉพาะเมื่อเลยเวลาที่เข้ารับ
                              if (_isPickUpTimePassed(pickUpTime))
                                Padding(
                                  padding: const EdgeInsets.only(top: 10),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: ElevatedButton(
                                          onPressed: () async {
                                            await _updateStatusNotReceived(
                                                isOrg: true);
                                          },
                                          child: const Text('ไม่เข้ารับอาหาร',
                                              style: TextStyle(
                                                  fontSize: 16,
                                                  fontWeight: FontWeight.bold)),
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor: Colors.red[700],
                                            foregroundColor: Colors.white,
                                            padding: const EdgeInsets.symmetric(
                                                vertical: 14),
                                            shape: RoundedRectangleBorder(
                                                borderRadius:
                                                    BorderRadius.circular(12)),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                            // แสดงหมายเหตุเมื่อถูกยกเลิก
                            if ((status == 2 || status == '2') &&
                                note != null &&
                                note != 'ไม่มี' &&
                                note.trim().isNotEmpty) ...[
                              Align(
                                alignment: Alignment.bottomRight,
                                child: Container(
                                  margin: const EdgeInsets.only(top: 12),
                                  padding: const EdgeInsets.symmetric(
                                      vertical: 8, horizontal: 14),
                                  decoration: BoxDecoration(
                                    color: Colors.red[50],
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(Icons.info_outline,
                                          color: Colors.red[400], size: 18),
                                      const SizedBox(width: 6),
                                      Text(
                                        'หมายเหตุ: $note',
                                        style: TextStyle(
                                          color: Colors.red[600],
                                          fontSize: 15,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                ],
              ),
            ),
          ));
    }

    // --- เดิม: สำหรับ order ของผู้ใช้ ---
    final user = widget.order['user'] ?? {};
    final orderInfo = widget.order['order_info'] ?? {};

    // ข้อมูลผู้ใช้
    final userImg =
        user['user_img']?.toString() ?? user['image_url']?.toString() ?? '';
    final userImgUrl = userImg.isNotEmpty
        ? (userImg.startsWith('http') ? userImg : ApiConfig.baseUrl + userImg)
        : '';
    final userName = user['user_name']?.toString() ?? '-';
    final userSurname = user['user_surname']?.toString() ?? '-';

    // เวลาที่เข้ารับ
    String showTime = '';
    final pickUpTime = orderInfo['pick_up_time']?.toString() ?? '';
    if (pickUpTime.isNotEmpty && pickUpTime.length >= 16) {
      showTime = pickUpTime.substring(11, 16);
    }

    // รวมราคาและจำนวน
    double totalPrice = ordersGroup.fold(0, (sum, order) {
      final post = order['post'] ?? {};
      final price = (post['price_special'] ?? 0);
      final qty = (order['order_info']?['post_quantity'] ?? 1);
      return sum +
          (price is int ? price : int.tryParse(price.toString()) ?? 0) *
              (qty is int ? qty : int.tryParse(qty.toString()) ?? 1);
    });

    int totalItems = ordersGroup.fold(0, (sum, order) {
      final qty = (order['order_info']?['post_quantity'] ?? 1);
      return sum + (qty is int ? qty : int.tryParse(qty.toString()) ?? 1);
    });

    // รวม saved waste (แก้ไขตรงนี้)
    double totalSavedWaste = ordersGroup.fold(0.0, (sum, o) {
      final post = o['post'] ?? {};
      final qty = (o['order_info']?['post_quantity'] ?? 1);
      final savedWaste =
          double.tryParse(post['saved_waste']?.toString() ?? '0') ?? 0.0;
      final quantity = qty is int ? qty : int.tryParse(qty.toString()) ?? 1;
      return sum + (savedWaste * quantity);
    });

    // สถานะ
    final status = orderInfo['status'];
    final statusCp = orderInfo['status_cp'];
    String statusText = 'รอการยืนยัน';
    Color statusColor = Colors.orange;
    IconData statusIcon = Icons.calendar_month;
    if (status == 0 || status == '0') {
      statusText = 'รอการยืนยัน';
      statusColor = Colors.orange;
      statusIcon = Icons.calendar_month;
    } else if ((status == 1 || status == '1' || status == 3 || status == '3') &&
        statusCp == 1) {
      statusText = 'เสร็จสมบูรณ์';
      statusColor = Colors.green;
      statusIcon = Icons.verified;
    } else if (status == 1 || status == '1' || status == 3 || status == '3') {
      statusText = 'ยืนยันสำเร็จ';
      statusColor = Colors.blue;
      statusIcon = Icons.check_circle;
    } else if (status == 2 || status == '2') {
      statusText = 'ถูกยกเลิก';
      statusColor = Colors.red;
      statusIcon = Icons.cancel;
    } else if (status == 4 || status == '4') {
      statusText = 'ไม่เข้ารับอาหาร';
      statusColor = Colors.red;
      statusIcon = Icons.block;
    }

    final note = orderInfo['ps']?.toString() ?? 'ไม่มี';

    // เช็คประเภท (คำขอ/คำสั่งซื้อ) - เช็คทุกรายการในกลุ่ม
    final bool hasAllFree = ordersGroup.any((order) {
      final post = order['post'] ?? {};
      final priceSpecial = post['price_special'];
      return priceSpecial == 0 || priceSpecial == '0';
    });
    final bool hasPaid = ordersGroup.any((order) {
      final post = order['post'] ?? {};
      final priceSpecial = post['price_special'];
      return priceSpecial != 0 && priceSpecial != '0';
    });

    String orderTitle;
    if (hasAllFree && hasPaid) {
      orderTitle = 'รายละเอียดคำสั่งซื้อ / คำขอ';
    } else if (hasAllFree) {
      orderTitle = 'รายละเอียดคำขอ';
    } else {
      orderTitle = 'รายละเอียดคำสั่งซื้อ';
    }

    return Scaffold(
        backgroundColor: Colors.grey[50],
        appBar: AppBar(
          title: Text(
            orderTitle,
            style: const TextStyle(color: Colors.black),
          ),
          backgroundColor: Colors.white,
          foregroundColor: Colors.black,
          elevation: 0,
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 18, top: 18),
              child: GestureDetector(
                onTap: () {
                  Navigator.pop(context);
                },
                child: Text(
                  'เสร็จสิ้น',
                  style: TextStyle(
                    color: Colors.green[600],
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
              ),
            ),
          ],
        ),
        body: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 0, vertical: 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // โปรไฟล์ผู้ใช้
                Padding(
                  padding: const EdgeInsets.only(
                      top: 12, left: 24, right: 24, bottom: 0),
                  child: Row(
                    children: [
                      Container(
                        width: 56,
                        height: 56,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.grey[200],
                          border: Border.all(color: Colors.white, width: 2),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.08),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: userImgUrl.isNotEmpty
                            ? ClipOval(
                                child: Image.network(
                                  userImgUrl,
                                  fit: BoxFit.cover,
                                  width: 56,
                                  height: 56,
                                  errorBuilder: (_, __, ___) => Icon(
                                      Icons.person,
                                      color: Colors.grey[400],
                                      size: 36),
                                ),
                              )
                            : Icon(Icons.person,
                                color: Colors.grey[400], size: 36),
                      ),
                      const SizedBox(width: 14),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'จากผู้ใช้',
                            style: TextStyle(
                              fontSize: 15,
                              color: Colors.black54,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '$userName $userSurname',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 20,
                              color: Colors.black,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                // กล่องรายละเอียด
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  child: Container(
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(18),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.08),
                          blurRadius: 10,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          vertical: 22, horizontal: 18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'สถานะ',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                              color: Colors.black,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Icon(statusIcon, color: statusColor, size: 32),
                              const SizedBox(width: 10),
                              Text(
                                statusText,
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 18,
                                  color: statusColor,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 18),
                          // --- แสดงรายการอาหารทั้งหมดในกลุ่ม (แนวตั้งต่อกัน) ---
                          ...ordersGroup.map((order) {
                            final post = order['post'] ?? {};
                            final foodName =
                                post['post_name']?.toString() ?? '-';
                            final qty = (order['order_info']?['post_quantity']
                                    ?.toString() ??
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
                              padding: const EdgeInsets.only(bottom: 12),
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
                                            borderRadius:
                                                BorderRadius.circular(8),
                                            child: Image.network(
                                              imageUrl,
                                              fit: BoxFit.cover,
                                              errorBuilder: (context, error,
                                                      stackTrace) =>
                                                  Container(
                                                color: Colors.grey[200],
                                                child: Icon(Icons.fastfood,
                                                    color: Colors.grey[400],
                                                    size: 32),
                                              ),
                                            ),
                                          )
                                        : Icon(Icons.fastfood,
                                            color: Colors.grey[400], size: 32),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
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
                                                  decoration: TextDecoration
                                                      .lineThrough,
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
                                                    : Color.fromARGB(
                                                        255, 13, 146, 20),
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
                          }).toList(),
                          // ปริมาณขยะอาหารที่ลด (แก้ไขตรงนี้)
                          _buildDetailRow('ปริมาณขยะอาหารที่ลด',
                              '${totalSavedWaste.toStringAsFixed(2)} กก.',
                              bold: true),
                          // วันเวลาหมดอายุ
                          _buildDetailRow(
                            'วันเวลาหมดอายุ',
                            (() {
                              final post = ordersGroup.isNotEmpty
                                  ? ordersGroup[0]['post'] ?? {}
                                  : {};
                              final expireDate =
                                  post['expiration_date']?.toString() ?? '';
                              String expireShow = '';
                              if (expireDate.isNotEmpty &&
                                  expireDate.length >= 16) {
                                try {
                                  DateTime dt;
                                  if (expireDate.contains('-')) {
                                    dt = DateTime.parse(expireDate);
                                  } else {
                                    final parts = expireDate.split(' ');
                                    final dateParts = parts[0].split('/');
                                    final timeParts = parts.length > 1
                                        ? parts[1].split(':')
                                        : ['00', '00', '00'];
                                    dt = DateTime(
                                      int.parse(dateParts[2]),
                                      int.parse(dateParts[1]),
                                      int.parse(dateParts[0]),
                                      int.parse(timeParts[0]),
                                      int.parse(timeParts[1]),
                                      timeParts.length > 2
                                          ? int.parse(timeParts[2])
                                          : 0,
                                    );
                                  }
                                  final thaiMonths = [
                                    '',
                                    'ม.ค.',
                                    'ก.พ.',
                                    'มี.ค.',
                                    'เม.ย.',
                                    'พ.ค.',
                                    'มิ.ย.',
                                    'ก.ค.',
                                    'ส.ค.',
                                    'ก.ย.',
                                    'ต.ค.',
                                    'พ.ย.',
                                    'ธ.ค.'
                                  ];
                                  final day = dt.day;
                                  final month = thaiMonths[dt.month];
                                  final year = dt.year + 543;
                                  final hour =
                                      dt.hour.toString().padLeft(2, '0');
                                  final min =
                                      dt.minute.toString().padLeft(2, '0');
                                  expireShow =
                                      '$day $month $year $hour:$min น.';
                                } catch (_) {
                                  expireShow = expireDate;
                                }
                              }
                              return expireShow;
                            })(),
                            bold: true,
                          ),
                          // เวลาที่เข้ารับ
                          _buildDetailRow('เวลาที่เข้ารับ', showTime,
                              bold: true),
                          // วันเวลาทำรายการเสร็จสมบูรณ์ (เฉพาะสถานะเสร็จสมบูรณ์)
                          if (status == 3 || status == '3')
                            _buildDetailRow(
                              'เสร็จสมบูรณ์',
                              (() {
                                final completeDate =
                                    orderInfo['oder_complete_date']
                                            ?.toString() ??
                                        '';
                                if (completeDate.isEmpty) return '-';
                                try {
                                  DateTime dt;
                                  if (completeDate.contains('-')) {
                                    dt = DateTime.parse(completeDate);
                                  } else {
                                    final parts = completeDate.split(' ');
                                    final dateParts = parts[0].split('/');
                                    final timeParts = parts.length > 1
                                        ? parts[1].split(':')
                                        : ['00', '00', '00'];
                                    dt = DateTime(
                                      int.parse(dateParts[2]),
                                      int.parse(dateParts[1]),
                                      int.parse(dateParts[0]),
                                      int.parse(timeParts[0]),
                                      int.parse(timeParts[1]),
                                      timeParts.length > 2
                                          ? int.parse(timeParts[2])
                                          : 0,
                                    );
                                  }
                                  final thaiMonths = [
                                    '',
                                    'ม.ค.',
                                    'ก.พ.',
                                    'มี.ค.',
                                    'เม.ย.',
                                    'พ.ค.',
                                    'มิ.ย.',
                                    'ก.ค.',
                                    'ส.ค.',
                                    'ก.ย.',
                                    'ต.ค.',
                                    'พ.ย.',
                                    'ธ.ค.'
                                  ];
                                  final day = dt.day;
                                  final month = thaiMonths[dt.month];
                                  final year = dt.year + 543;
                                  final hour =
                                      dt.hour.toString().padLeft(2, '0');
                                  final min =
                                      dt.minute.toString().padLeft(2, '0');
                                  return '$day $month $year $hour:$min น.';
                                } catch (_) {
                                  return completeDate;
                                }
                              })(),
                              bold: true,
                              color: Colors.green[700],
                            ),
                          const SizedBox(height: 10),
                          // รวมราคาและจำนวน
                          Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              Text(
                                'อาหาร $totalItems รายการ',
                                style: const TextStyle(
                                    fontSize: 15, color: Colors.black87),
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
                          const SizedBox(height: 18),
                          // เฉพาะสถานะรอการยืนยันเท่านั้นที่แสดงปุ่ม
                          if (status == 0 || status == '0') ...[
                            Row(
                              children: [
                                Expanded(
                                  child: ElevatedButton(
                                    onPressed: () async {
                                      // ยืนยันคำสั่งซื้อ/คำขอของผู้ใช้ (อัพเดต status = 1)
                                      bool allSuccess = true;
                                      String errorMessage = '';
                                      for (final order in ordersGroup) {
                                        final orderUserId =
                                            order['order_user_id']
                                                    ?.toString() ??
                                                '';
                                        if (orderUserId.isEmpty) continue;
                                        final post = order['post'] ?? {};
                                        final postId =
                                            post['post_id']?.toString() ?? '';
                                        final orderQuantity = int.tryParse(
                                                order['order_info']
                                                            ?['post_quantity']
                                                        ?.toString() ??
                                                    '1') ??
                                            1;
                                        // เช็คและอัพเดต post_quantity
                                        final postUrl =
                                            '${ApiConfig.baseUrl}${ApiConfig.getRestaurantPosts}?post_id=$postId';
                                        final postRes = await http.get(
                                            Uri.parse(postUrl),
                                            headers: ApiConfig.headers);
                                        int newQuantity = 0;
                                        bool isFoodOut = false;
                                        bool isOverOrder = false;
                                        if (postRes.statusCode == 200) {
                                          final postData =
                                              postRes.body.isNotEmpty
                                                  ? postRes.body
                                                  : '{}';
                                          final postJson =
                                              postData.startsWith('{')
                                                  ? jsonDecode(postData)
                                                  : {};
                                          if (postJson is Map &&
                                              postJson['data'] is List &&
                                              postJson['data'].isNotEmpty) {
                                            final postDetail =
                                                postJson['data'][0];
                                            final currentQuantity =
                                                int.tryParse(postDetail[
                                                                'post_quantity']
                                                            ?.toString() ??
                                                        '0') ??
                                                    0;
                                            newQuantity =
                                                currentQuantity - orderQuantity;
                                            if (orderQuantity >
                                                currentQuantity) {
                                              isOverOrder = true;
                                            }
                                            if (newQuantity < 0) {
                                              isFoodOut = true;
                                              newQuantity = 0;
                                            }
                                            // อัพเดต post_quantity
                                            final updateUrl =
                                                '${ApiConfig.baseUrl}${ApiConfig.getRestaurantPosts}';
                                            await http.post(
                                              Uri.parse(updateUrl),
                                              headers: ApiConfig.headers,
                                              body: jsonEncode({
                                                "post_id":
                                                    int.tryParse(postId) ??
                                                        postId,
                                                "post_quantity": newQuantity,
                                                "_method": "PUT"
                                              }),
                                            );
                                          }
                                        }
                                        if (isOverOrder || isFoodOut) {
                                          allSuccess = false;
                                          errorMessage = isOverOrder
                                              ? 'จำนวนในรายการเกินกว่าจำนวนที่มี'
                                              : 'อาหารหมด';
                                          break;
                                        }
                                        // อัพเดตสถานะ order_user เป็น status = 1
                                        final url =
                                            '${ApiConfig.baseUrl}/order_user.php';
                                        final response = await http.post(
                                          Uri.parse(url),
                                          headers: {
                                            "Content-Type": "application/json"
                                          },
                                          body: jsonEncode({
                                            "order_user_id":
                                                int.tryParse(orderUserId) ??
                                                    orderUserId,
                                            "status": 1,
                                            "_method": "PUT"
                                          }),
                                        );

                                        print(
                                            'Update response status: ${response.statusCode}');
                                        print(
                                            'Update response body: ${response.body}');

                                        if (response.statusCode != 200) {
                                          allSuccess = false;
                                          errorMessage =
                                              'เกิดข้อผิดพลาดในการยืนยัน';
                                          break;
                                        }

                                        // เช็คว่า API response เป็น success หรือไม่
                                        try {
                                          final responseData =
                                              jsonDecode(response.body);
                                          if (responseData['success'] != true) {
                                            allSuccess = false;
                                            errorMessage =
                                                responseData['message'] ??
                                                    'เกิดข้อผิดพลาดในการยืนยัน';
                                            break;
                                          }
                                        } catch (e) {
                                          allSuccess = false;
                                          errorMessage =
                                              'เกิดข้อผิดพลาดในการประมวลผลข้อมูล';
                                          break;
                                        }
                                      }
                                      if (!allSuccess) {
                                        showDialog(
                                            context: context,
                                            builder: (context) => AlertDialog(
                                                  shape: RoundedRectangleBorder(
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                              16)),
                                                  content: Column(
                                                    mainAxisSize:
                                                        MainAxisSize.min,
                                                    children: [
                                                      const SizedBox(
                                                          height: 16),
                                                      Text(
                                                        errorMessage,
                                                        style: TextStyle(
                                                          fontSize: 16,
                                                          color:
                                                              Colors.red[600],
                                                          fontWeight:
                                                              FontWeight.bold,
                                                        ),
                                                        textAlign:
                                                            TextAlign.center,
                                                      ),
                                                      const SizedBox(
                                                          height: 24),
                                                      SizedBox(
                                                        width: double.infinity,
                                                        child: ElevatedButton(
                                                          onPressed: () {
                                                            Navigator.of(
                                                                    context,
                                                                    rootNavigator:
                                                                        true)
                                                                .pop();
                                                            if (errorMessage ==
                                                                'อาหารหมด') {
                                                              Navigator.of(
                                                                      context)
                                                                  .pop(true);
                                                            }
                                                          },
                                                          child: const Text(
                                                              'ตกลง',
                                                              style: TextStyle(
                                                                  fontSize: 16,
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .bold)),
                                                          style: ElevatedButton
                                                              .styleFrom(
                                                            backgroundColor:
                                                                Colors.green,
                                                            foregroundColor:
                                                                Colors.white,
                                                            padding:
                                                                const EdgeInsets
                                                                    .symmetric(
                                                                    vertical:
                                                                        14),
                                                            shape: RoundedRectangleBorder(
                                                                borderRadius:
                                                                    BorderRadius
                                                                        .circular(
                                                                            12)),
                                                          ),
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ));
                                        return;
                                      }
                                      showDialog(
                                          context: context,
                                          builder: (context) => AlertDialog(
                                                shape: RoundedRectangleBorder(
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            16)),
                                                content: Column(
                                                  mainAxisSize:
                                                      MainAxisSize.min,
                                                  children: [
                                                    const SizedBox(height: 16),
                                                    Text(
                                                      'ยืนยันคำขอแล้ว',
                                                      style: const TextStyle(
                                                        fontSize: 18,
                                                        fontWeight:
                                                            FontWeight.w600,
                                                        color: Colors.black,
                                                      ),
                                                      textAlign:
                                                          TextAlign.center,
                                                    ),
                                                    const SizedBox(height: 24),
                                                    SizedBox(
                                                      width: double.infinity,
                                                      child: ElevatedButton(
                                                        onPressed: () {
                                                          Navigator.of(context,
                                                                  rootNavigator:
                                                                      true)
                                                              .pop();
                                                          Navigator.of(context)
                                                              .pushReplacement(
                                                            MaterialPageRoute(
                                                              builder: (context) =>
                                                                  OderRestaurantScreen(
                                                                restaurantId: widget
                                                                    .restaurantId,
                                                                email: widget
                                                                    .email,
                                                              ),
                                                            ),
                                                          );
                                                        },
                                                        child: const Text(
                                                            'ตกลง',
                                                            style: TextStyle(
                                                                fontSize: 16,
                                                                fontWeight:
                                                                    FontWeight
                                                                        .bold)),
                                                        style: ElevatedButton
                                                            .styleFrom(
                                                          backgroundColor:
                                                              Colors.green,
                                                          foregroundColor:
                                                              Colors.white,
                                                          padding:
                                                              const EdgeInsets
                                                                  .symmetric(
                                                                  vertical: 14),
                                                          shape: RoundedRectangleBorder(
                                                              borderRadius:
                                                                  BorderRadius
                                                                      .circular(
                                                                          12)),
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ));
                                    },
                                    child: const Text('ยืนยัน',
                                        style: TextStyle(
                                            fontSize: 16,
                                            fontWeight: FontWeight.bold)),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: Colors.green[600],
                                      foregroundColor: Colors.white,
                                      padding: const EdgeInsets.symmetric(
                                          vertical: 14),
                                      shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(12)),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: ElevatedButton(
                                    onPressed: () async {
                                      // ยกเลิกคำขอขององค์กร (อัพเดต status = 2)
                                      String cancelNote = '';
                                      await showDialog(
                                        context: context,
                                        builder: (context) {
                                          return AlertDialog(
                                            shape: RoundedRectangleBorder(
                                                borderRadius:
                                                    BorderRadius.circular(16)),
                                            title:
                                                const Text('กรุณากรอกหมายเหตุ'),
                                            content: TextField(
                                              autofocus: true,
                                              maxLines: 3,
                                              decoration: const InputDecoration(
                                                hintText:
                                                    'ระบุเหตุผลในการยกเลิก',
                                                border: OutlineInputBorder(),
                                              ),
                                              onChanged: (value) {
                                                cancelNote = value;
                                              },
                                            ),
                                            actions: [
                                              TextButton(
                                                onPressed: () =>
                                                    Navigator.of(context).pop(),
                                                child: const Text('ยกเลิก'),
                                              ),
                                              ElevatedButton(
                                                onPressed: () {
                                                  if (cancelNote.trim().isEmpty)
                                                    return;
                                                  Navigator.of(context).pop();
                                                },
                                                child: const Text('ยืนยัน'),
                                              ),
                                            ],
                                          );
                                        },
                                      );
                                      if (cancelNote.trim().isEmpty) return;
                                      bool allSuccess = true;
                                      for (final order in ordersGroup) {
                                        final orderOrgId =
                                            order['order_organizations_id']
                                                    ?.toString() ??
                                                '';
                                        if (orderOrgId.isEmpty) continue;
                                        final url =
                                            '${ApiConfig.baseUrl}/oder_organizations.php';
                                        final response = await http.post(
                                          Uri.parse(url),
                                          headers: {
                                            'Content-Type': 'application/json'
                                          },
                                          body: jsonEncode({
                                            "order_organizations_id":
                                                int.tryParse(orderOrgId) ??
                                                    orderOrgId,
                                            "status": 2,
                                            "ps": cancelNote,
                                            "_method": "PUT"
                                          }),
                                        );

                                        if (response.statusCode != 200) {
                                          allSuccess = false;
                                          break;
                                        }

                                        // เช็คว่า API response เป็น success หรือไม่
                                        try {
                                          final responseData =
                                              jsonDecode(response.body);
                                          if (responseData['success'] != true) {
                                            allSuccess = false;
                                            break;
                                          }
                                        } catch (e) {
                                          allSuccess = false;
                                          break;
                                        }
                                      }
                                      showDialog(
                                        context: context,
                                        builder: (context) => AlertDialog(
                                          shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(16)),
                                          content: Column(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              const SizedBox(height: 16),
                                              Text(
                                                allSuccess
                                                    ? 'ยกเลิกคำขอแล้ว'
                                                    : 'เกิดข้อผิดพลาดในการยกเลิก',
                                                style: const TextStyle(
                                                  fontSize: 18,
                                                  fontWeight: FontWeight.w600,
                                                  color: Colors.black,
                                                ),
                                                textAlign: TextAlign.center,
                                              ),
                                              const SizedBox(height: 24),
                                              SizedBox(
                                                width: double.infinity,
                                                child: ElevatedButton(
                                                  onPressed: () {
                                                    Navigator.of(context,
                                                            rootNavigator: true)
                                                        .pop();
                                                    Navigator.of(context)
                                                        .pop(true);
                                                  },
                                                  child: const Text('ตกลง',
                                                      style: TextStyle(
                                                          fontSize: 16,
                                                          fontWeight:
                                                              FontWeight.bold)),
                                                  style:
                                                      ElevatedButton.styleFrom(
                                                    backgroundColor:
                                                        Colors.green,
                                                    foregroundColor:
                                                        Colors.white,
                                                    padding: const EdgeInsets
                                                        .symmetric(
                                                        vertical: 14),
                                                    shape:
                                                        RoundedRectangleBorder(
                                                            borderRadius:
                                                                BorderRadius
                                                                    .circular(
                                                                        12)),
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      );
                                    },
                                    child: const Text('ยกเลิก',
                                        style: TextStyle(
                                            fontSize: 16,
                                            fontWeight: FontWeight.bold)),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: Colors.red[600],
                                      foregroundColor: Colors.white,
                                      padding: const EdgeInsets.symmetric(
                                          vertical: 14),
                                      shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(12)),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                          // ปุ่ม "เสร็จสมบูรณ์" เฉพาะสถานะยืนยันสำเร็จ (status == 1)
                          if ((status == 1 || status == '1') &&
                              statusCp != 1) ...[
                            Row(
                              children: [
                                Expanded(
                                  child: ElevatedButton(
                                    onPressed: () async {
                                      // อัพเดตสถานะเป็นเสร็จสมบูรณ์ (status = 3, status_cp = 1, oder_complete_date = now)
                                      bool allSuccess = true;
                                      String nowDateTime = DateTime.now()
                                          .toString()
                                          .substring(0, 19);
                                      for (final order in ordersGroup) {
                                        final orderUserId =
                                            order['order_user_id']
                                                    ?.toString() ??
                                                '';
                                        if (orderUserId.isEmpty) continue;
                                        final url =
                                            '${ApiConfig.baseUrl}/order_user.php';
                                        final response = await http.post(
                                          Uri.parse(url),
                                          headers: {
                                            "Content-Type": "application/json"
                                          },
                                          body: jsonEncode({
                                            "order_user_id":
                                                int.tryParse(orderUserId) ??
                                                    orderUserId,
                                            "status": 3,
                                            "status_cp": 1,
                                            "oder_complete_date": nowDateTime,
                                            "_method": "PUT"
                                          }),
                                        );
                                        if (response.statusCode != 200) {
                                          allSuccess = false;
                                          break;
                                        }
                                        try {
                                          final responseData =
                                              jsonDecode(response.body);
                                          if (responseData['success'] != true) {
                                            allSuccess = false;
                                            break;
                                          }
                                        } catch (e) {
                                          allSuccess = false;
                                          break;
                                        }
                                      }
                                      showDialog(
                                          context: context,
                                          builder: (context) => AlertDialog(
                                                shape: RoundedRectangleBorder(
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            16)),
                                                content: Column(
                                                  mainAxisSize:
                                                      MainAxisSize.min,
                                                  children: [
                                                    const SizedBox(height: 16),
                                                    Text(
                                                      allSuccess
                                                          ? 'เสร็จสมบูรณ์แล้ว'
                                                          : 'เกิดข้อผิดพลาด',
                                                      style: const TextStyle(
                                                        fontSize: 18,
                                                        fontWeight:
                                                            FontWeight.w600,
                                                        color: Colors.black,
                                                      ),
                                                      textAlign:
                                                          TextAlign.center,
                                                    ),
                                                    const SizedBox(height: 24),
                                                    SizedBox(
                                                      width: double.infinity,
                                                      child: ElevatedButton(
                                                        onPressed: () {
                                                          Navigator.of(context,
                                                                  rootNavigator:
                                                                      true)
                                                              .pop();
                                                          Navigator.of(context)
                                                              .pushReplacement(
                                                            MaterialPageRoute(
                                                              builder: (context) =>
                                                                  OderRestaurantScreen(
                                                                restaurantId: widget
                                                                    .restaurantId,
                                                                email: widget
                                                                    .email,
                                                              ),
                                                            ),
                                                          );
                                                        },
                                                        child: const Text(
                                                            'ตกลง',
                                                            style: TextStyle(
                                                                fontSize: 16,
                                                                fontWeight:
                                                                    FontWeight
                                                                        .bold)),
                                                        style: ElevatedButton
                                                            .styleFrom(
                                                          backgroundColor:
                                                              Colors.green,
                                                          foregroundColor:
                                                              Colors.white,
                                                          padding:
                                                              const EdgeInsets
                                                                  .symmetric(
                                                                  vertical: 14),
                                                          shape: RoundedRectangleBorder(
                                                              borderRadius:
                                                                  BorderRadius
                                                                      .circular(
                                                                          12)),
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ));
                                    },
                                    child: const Text('เสร็จสมบูรณ์',
                                        style: TextStyle(
                                            fontSize: 16,
                                            fontWeight: FontWeight.bold)),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: Colors.green[700],
                                      foregroundColor: Colors.white,
                                      padding: const EdgeInsets.symmetric(
                                          vertical: 14),
                                      shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(12)),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            // ปุ่ม "ไม่เข้ารับอาหาร" เฉพาะเมื่อเลยเวลาที่เข้ารับ
                            if (_isPickUpTimePassed(pickUpTime))
                              Padding(
                                padding: const EdgeInsets.only(top: 10),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: ElevatedButton(
                                        onPressed: () async {
                                          await _updateStatusNotReceived(
                                              isOrg: false);
                                        },
                                        child: const Text('ไม่เข้ารับอาหาร',
                                            style: TextStyle(
                                                fontSize: 16,
                                                fontWeight: FontWeight.bold)),
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: Colors.red[700],
                                          foregroundColor: Colors.white,
                                          padding: const EdgeInsets.symmetric(
                                              vertical: 14),
                                          shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(12)),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                          // แสดงหมายเหตุเมื่อถูกยกเลิก
                          if ((status == 2 || status == '2') &&
                              note != null &&
                              note != 'ไม่มี' &&
                              note.trim().isNotEmpty) ...[
                            Align(
                              alignment: Alignment.bottomRight,
                              child: Container(
                                margin: const EdgeInsets.only(top: 12),
                                padding: const EdgeInsets.symmetric(
                                    vertical: 8, horizontal: 14),
                                decoration: BoxDecoration(
                                  color: Colors.red[50],
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.info_outline,
                                        color: Colors.red[400], size: 18),
                                    const SizedBox(width: 6),
                                    Text(
                                      'หมายเหตุ: $note',
                                      style: TextStyle(
                                        color: Colors.red[600],
                                        fontSize: 15,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
              ],
            ),
          ),
        ));
  }

  static Widget _buildDetailRow(String label, String value,
      {bool bold = false, Color? color}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Text(
            '$label : ',
            style: const TextStyle(fontSize: 16, color: Colors.black87),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontSize: 16,
                color: color ?? const Color.fromARGB(255, 60, 170, 26),
                fontWeight: bold ? FontWeight.bold : FontWeight.normal,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}
