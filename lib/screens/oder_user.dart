import 'restaurent_map.dart';
import '../config/api_config.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

class OderUserScreen extends StatelessWidget {
  final Map<String, dynamic> order;
  final String userId;
  final String email;

  const OderUserScreen({
    Key? key,
    required this.order,
    required this.userId,
    required this.email,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    // --- ดึง orders ทั้งหมดที่ oder_nb เดียวกัน ---
    final oderNb = order['order_info']?['order_nb']?.toString() ?? '';
    final userIdStr = order['user']?['user_id']?.toString() ?? userId;
    // สมมติ orders ถูกส่งมาทาง arguments (ถ้าไม่มีให้ใช้ order เดียว)
    final args = ModalRoute.of(context)?.settings.arguments;
    List<Map<String, dynamic>> ordersGroup = [order];

    // --- รับ ordersGroup จาก arguments ถ้ามี ---
    if (args is Map && args.containsKey('ordersGroup')) {
      ordersGroup = List<Map<String, dynamic>>.from(args['ordersGroup']);
    } else if (args is Map && args.containsKey('orders')) {
      // กรณีส่ง orders ทั้งหมดมา ให้กรองเฉพาะ oder_nb เดียวกัน
      final allOrders = List<Map<String, dynamic>>.from(args['orders']);
      ordersGroup = allOrders.where((o) {
        final oOderNb = o['order_info']?['order_nb']?.toString() ?? '';
        return oOderNb == oderNb;
      }).toList();
      if (ordersGroup.isEmpty) ordersGroup = [order];
    }

    // ถ้าไม่มี group ให้ดึงจาก order เดียว
    if (ordersGroup.isEmpty) ordersGroup = [order];

    // --- ส่วนแสดงข้อมูล ---
    final restaurant = order['restaurant'] ?? {};
    final restaurantImg = restaurant['image_url']?.toString() ?? '';
    final restaurantImgUrl = restaurantImg.isNotEmpty
        ? (restaurantImg.startsWith('http')
            ? restaurantImg
            : ApiConfig.baseUrl + restaurantImg)
        : '';
    final restaurantName = restaurant['restaurants_name']?.toString() ?? '-';

    // เวลาที่เข้ารับ
    String showTime = '';
    final pickUpTime = order['order_info']?['pick_up_time']?.toString() ?? '';
    if (pickUpTime.isNotEmpty && pickUpTime.length >= 16) {
      showTime = pickUpTime.substring(11, 16);
    }

    // รวมราคาและจำนวน
    double totalPrice = ordersGroup.fold(0, (sum, o) {
      final post = o['post'] ?? {};
      final price = (post['price_special'] ?? 0);
      final qty = (o['order_info']?['post_quantity'] ?? 1);
      return sum +
          (price is int ? price : int.tryParse(price.toString()) ?? 0) *
              (qty is int ? qty : int.tryParse(qty.toString()) ?? 1);
    });
    int totalItems = ordersGroup.fold(0, (sum, o) {
      final qty = (o['order_info']?['post_quantity'] ?? 1);
      return sum + (qty is int ? qty : int.tryParse(qty.toString()) ?? 1);
    });

    // สถานะ ใช้ order แรก
    final orderInfoMain =
        order['order_info'] ?? {}; // เปลี่ยนชื่อเป็น orderInfoMain
    final statusRaw = orderInfoMain['status']?.toString() ?? '0';
    int status = int.tryParse(statusRaw) ?? 0;
    String statusText;
    Color statusColor;
    IconData statusIcon;

    if (status == 0) {
      statusText = 'รอการยืนยันจากร้านอาหาร';
      statusColor = Colors.orange;
      statusIcon = Icons.calendar_month;
    } else if (status == 1) {
      statusText = 'ร้านอาหารยืนยันคำสั่งซื้อแล้ว';
      statusColor = Colors.green;
      statusIcon = Icons.check_circle;
    } else if (status == 2) {
      statusText = 'คำสั่งซื้อถูกยกเลิก';
      statusColor = Colors.red;
      statusIcon = Icons.cancel;
    } else if (status == 3) {
      statusText = 'คำสั่งซื้อเสร็จสมบูรณ์แล้ว';
      statusColor = Colors.green;
      statusIcon = Icons.check_circle;
    } else {
      statusText = 'สถานะไม่ได้มารับอาหาร';
      statusColor = const Color.fromARGB(255, 255, 5, 5);
      statusIcon = Icons.help;
    }

    // --- เพิ่มตัวแปร isFree, note, screenContext ---
    final post = order['post'] ?? {};
    final orderInfo = order['order_info'] ?? {};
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
      orderTitle = 'รายละเอียดคำสั่งซื้อ และ คำขอ';
    } else if (hasAllFree) {
      orderTitle = 'รายละเอียดคำขอ';
    } else {
      orderTitle = 'รายละเอียดคำสั่งซื้อ';
    }

    final screenContext = context;

    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        title: Text(
          orderTitle, // ใช้ title ที่ dynamic
          style: TextStyle(color: Colors.black),
        ),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 0, vertical: 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Profile ร้าน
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
                      child: restaurantImgUrl.isNotEmpty
                          ? ClipOval(
                              child: Image.network(
                                restaurantImgUrl,
                                fit: BoxFit.cover,
                                width: 56,
                                height: 56,
                                errorBuilder: (_, __, ___) =>
                                    Container(color: Colors.grey[300]),
                              ),
                            )
                          : Icon(Icons.store,
                              color: Colors.grey[400], size: 36),
                    ),
                    const SizedBox(width: 14),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'จากร้าน',
                          style: TextStyle(
                            fontSize: 15,
                            color: Colors.black54,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          restaurantName,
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
                        ...ordersGroup.map((o) {
                          final post = o['post'] ?? {};
                          final foodName = post['post_name']?.toString() ?? '-';
                          final qty =
                              (o['order_info']?['post_quantity']?.toString() ??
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
                                            errorBuilder:
                                                (context, error, stackTrace) =>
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
                                                decoration:
                                                    TextDecoration.lineThrough,
                                              ),
                                            ),
                                          const SizedBox(width: 4),
                                          Text(
                                            priceSpecial == 0
                                                ? '฿0'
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
                        }),
                        // ปริมาณขยะอาหารที่ลด - คำนวณรวมจากทุกรายการ
                        _buildDetailRow(
                          'ปริมาณขยะอาหารที่ลด',
                          () {
                            double totalSavedWaste =
                                ordersGroup.fold(0.0, (sum, o) {
                              final post = o['post'] ?? {};
                              final qty =
                                  (o['order_info']?['post_quantity'] ?? 1);
                              final savedWaste = double.tryParse(
                                      post['saved_waste']?.toString() ?? '0') ??
                                  0.0;
                              final quantity = qty is int
                                  ? qty
                                  : int.tryParse(qty.toString()) ?? 1;
                              return sum + (savedWaste * quantity);
                            });
                            return '${totalSavedWaste.toStringAsFixed(2)} กก.';
                          }(),
                          bold: true,
                        ),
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
                                final hour = dt.hour.toString().padLeft(2, '0');
                                final min =
                                    dt.minute.toString().padLeft(2, '0');
                                expireShow = '$day $month $year $hour:$min น.';
                              } catch (_) {
                                expireShow = expireDate;
                              }
                            }
                            return expireShow;
                          })(),
                          bold: true,
                        ),
                        // เวลาที่เข้ารับ
                        _buildDetailRow('เวลาที่เข้ารับ', showTime, bold: true),
                        // วันเวลาทำรายการเสร็จสมบูรณ์
                        if (status == 3)
                          _buildDetailRow(
                            'เสร็จสมบูรณ์',
                            (() {
                              final completeDate =
                                  orderInfo['oder_complete_date']?.toString() ??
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
                                final hour = dt.hour.toString().padLeft(2, '0');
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
                        // ปุ่มตามสถานะ
                        const SizedBox(height: 18),
                        if (status == 1)
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton.icon(
                              onPressed: () {
                                // ไปหน้า restaurent_map.dart พร้อมข้อมูลร้านอาหาร
                                Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (context) => RestaurentMapScreen(
                                        restaurant: {
                                          'restaurants_id':
                                              restaurant['restaurants_id'] ??
                                                  '',
                                          'restaurants_name':
                                              restaurant['restaurants_name'] ??
                                                  '',
                                          'address':
                                              restaurant['address'] ?? '',
                                          'latitude': restaurant['latitude'] ??
                                              '19.98586940',
                                          'longitude':
                                              restaurant['longitude'] ??
                                                  '99.84446340',
                                          'image_url':
                                              restaurant['image_url'] ?? '',
                                        },
                                        userId: userId,
                                        email: email,
                                        order: order,
                                      ),
                                    ));
                              },
                              icon:
                                  const Icon(Icons.store, color: Colors.white),
                              label: const Text(
                                'ไปรับอาหารที่ร้าน',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.green,
                                foregroundColor: Colors.white,
                                padding:
                                    const EdgeInsets.symmetric(vertical: 14),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                            ),
                          )
                        else if (status == 0)
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton(
                              onPressed: () async {
                                // ลบทุก order ใน ordersGroup (DELETE)
                                bool allSuccess = true;
                                for (final o in ordersGroup) {
                                  final orderUserId =
                                      o['order_user_id']?.toString() ?? '';
                                  if (orderUserId.isEmpty) continue;
                                  final url =
                                      '${ApiConfig.baseUrl}/order_user.php';
                                  final response = await http.post(
                                    Uri.parse(url),
                                    headers: {
                                      'Content-Type': 'application/json'
                                    },
                                    body:
                                        '{"order_user_id":$orderUserId,"_method":"DELETE"}',
                                  );
                                  if (response.statusCode != 200) {
                                    allSuccess = false;
                                  }
                                }
                                showDialog(
                                  context: context,
                                  builder: (context) => AlertDialog(
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                    content: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const SizedBox(height: 16),
                                        Text(
                                          allSuccess
                                              ? (hasAllFree && hasPaid
                                                  ? 'ยกเลิกคำสั่งซื้อ และ คำขอแล้ว'
                                                  : hasAllFree
                                                      ? 'ยกเลิกคำขอแล้ว'
                                                      : 'ยกเลิกคำสั่งซื้อแล้ว')
                                              : 'เกิดข้อผิดพลาดในการยกเลิกบางรายการ',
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
                                              Navigator.of(context).pop();
                                            },
                                            child: const Text(
                                              'ตกลง',
                                              style: TextStyle(
                                                fontSize: 16,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                            style: ElevatedButton.styleFrom(
                                              backgroundColor: Colors.green,
                                              foregroundColor: Colors.white,
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      vertical: 14),
                                              shape: RoundedRectangleBorder(
                                                borderRadius:
                                                    BorderRadius.circular(12),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.red[600],
                                foregroundColor: Colors.white,
                                padding:
                                    const EdgeInsets.symmetric(vertical: 14),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              child: Text(
                                hasAllFree && hasPaid
                                    ? 'ยกเลิกคำสั่งซื้อ และ คำขอ'
                                    : hasAllFree
                                        ? 'ยกเลิกคำขอ'
                                        : 'ยกเลิกคำสั่งซื้อ',
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                        // ถ้า status == 2
                        if (status == 2 && note.isNotEmpty)
                          Align(
                            alignment: Alignment.bottomRight,
                            child: Padding(
                              padding: const EdgeInsets.only(top: 18, right: 4),
                              child: Text(
                                'หมายเหตุ: $note',
                                style: const TextStyle(
                                  color: Colors.red,
                                  fontSize: 15,
                                  fontWeight: FontWeight.bold,
                                ),
                                textAlign: TextAlign.right,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 18),
            ],
          ),
        ),
      ),
    );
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
                color: color ?? Colors.orange,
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
