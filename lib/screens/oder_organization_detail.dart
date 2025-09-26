import 'restaurent_map.dart';
import 'oder_organization.dart';
import '../config/api_config.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

class OderOrganizationDetailScreen extends StatelessWidget {
  final Map<String, dynamic> order;
  final String organizationId;
  final String email;
  const OderOrganizationDetailScreen({
    Key? key,
    required this.order,
    required this.organizationId,
    required this.email,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final oderNb = order['order_info']?['order_nb']?.toString() ?? '';
    final args = ModalRoute.of(context)?.settings.arguments;
    List<Map<String, dynamic>> ordersGroup = [order];
    if (args is Map && args.containsKey('ordersGroup')) {
      ordersGroup = List<Map<String, dynamic>>.from(args['ordersGroup']);
    }
    if (ordersGroup.isEmpty) ordersGroup = [order];
    final restaurant = order['restaurant'] ?? {};
    final restaurantImg = restaurant['image_url']?.toString() ?? '';
    final restaurantImgUrl = restaurantImg.isNotEmpty
        ? (restaurantImg.startsWith('http')
            ? restaurantImg
            : ApiConfig.baseUrl + restaurantImg)
        : '';
    final restaurantName = restaurant['restaurants_name']?.toString() ?? '-';
    String showTime = '';
    final pickUpTime = order['order_info']?['pick_up_time']?.toString() ?? '';
    if (pickUpTime.isNotEmpty && pickUpTime.length >= 16) {
      showTime = pickUpTime.substring(11, 16);
    }
    int totalItems = ordersGroup.fold(0, (sum, o) {
      final qty = (o['order_info']?['post_quantity'] ?? 1);
      return sum + (qty is int ? qty : int.tryParse(qty.toString()) ?? 1);
    });
    final orderInfoMain = order['order_info'] ?? {};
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
      statusText = 'ร้านอาหารยืนยันคำขอแล้ว';
      statusColor = Colors.green;
      statusIcon = Icons.check_circle;
    } else if (status == 2) {
      statusText = 'คำขอถูกยกเลิก';
      statusColor = Colors.red;
      statusIcon = Icons.cancel;
    } else if (status == 3) {
      statusText = 'คำขอเสร็จสมบูรณ์แล้ว';
      statusColor = Colors.green;
      statusIcon = Icons.check_circle;
    } else {
      statusText = 'สถานะไม่ได้มารับอาหาร';
      statusColor = const Color.fromARGB(255, 255, 5, 5);
      statusIcon = Icons.help;
    }
    final orderInfo = order['order_info'] ?? {};
    final note = orderInfo['ps']?.toString() ?? 'ไม่มี';
    final bool hasAllFree = ordersGroup.every((order) {
      final post = order['post'] ?? {};
      final priceSpecial = post['price_special'];
      return priceSpecial == 0 || priceSpecial == '0';
    });
    String orderTitle = 'รายละเอียดคำขอ';
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        title: Text(orderTitle, style: TextStyle(color: Colors.black)),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios, color: Colors.black),
          onPressed: () {
            Navigator.of(context).pop();
          },
        ),
      ),
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 0, vertical: 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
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
                        const Text('จากร้าน',
                            style:
                                TextStyle(fontSize: 15, color: Colors.black54)),
                        const SizedBox(height: 2),
                        Text(restaurantName,
                            style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 20,
                                color: Colors.black)),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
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
                        const Text('สถานะ',
                            style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                                color: Colors.black)),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Icon(statusIcon, color: statusColor, size: 32),
                            const SizedBox(width: 10),
                            Text(statusText,
                                style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 18,
                                    color: statusColor)),
                          ],
                        ),
                        const SizedBox(height: 18),
                        ...ordersGroup.map((o) {
                          final post = o['post'] ?? {};
                          final foodName = post['post_name']?.toString() ?? '-';
                          final qty =
                              (o['order_info']?['post_quantity']?.toString() ??
                                  '-');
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
                                      Text(foodName,
                                          style: const TextStyle(
                                              fontSize: 16,
                                              fontWeight: FontWeight.w600,
                                              color: Colors.black),
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis),
                                      const SizedBox(height: 2),
                                      Text('x$qty',
                                          style: TextStyle(
                                              fontSize: 13,
                                              color: Colors.grey[700])),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          );
                        }),
                        _buildDetailRow('ปริมาณขยะอาหารที่ลด', () {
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
                        }(), bold: true),
                        _buildDetailRow('วันเวลาหมดอายุ', (() {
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
                              final min = dt.minute.toString().padLeft(2, '0');
                              expireShow = '$day $month $year $hour:$min น.';
                            } catch (_) {
                              expireShow = expireDate;
                            }
                          }
                          return expireShow;
                        })(), bold: true),
                        _buildDetailRow('เวลาที่เข้ารับ', showTime, bold: true),
                        if (status == 3)
                          _buildDetailRow('เสร็จสมบูรณ์', (() {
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
                              final min = dt.minute.toString().padLeft(2, '0');
                              return '$day $month $year $hour:$min น.';
                            } catch (_) {
                              return completeDate;
                            }
                          })(), bold: true, color: Colors.green[700]),
                        const SizedBox(height: 10),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            Text('อาหาร $totalItems รายการ',
                                style: const TextStyle(
                                    fontSize: 15, color: Colors.black87)),
                          ],
                        ),
                        // เพิ่มปุ่มนำทางเมื่อสถานะยืนยันแล้ว
                        if (status == 1)
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton.icon(
                              onPressed: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (context) => RestaurentMapScreen(
                                      restaurant: {
                                        'restaurants_id':
                                            restaurant['restaurants_id'] ?? '',
                                        'restaurants_name':
                                            restaurant['restaurants_name'] ??
                                                '',
                                        'address': restaurant['address'] ?? '',
                                        'latitude': restaurant['latitude'] ??
                                            '19.98586940',
                                        'longitude': restaurant['longitude'] ??
                                            '99.84446340',
                                        'image_url':
                                            restaurant['image_url'] ?? '',
                                      },
                                      userId: organizationId,
                                      email: email,
                                      order: order,
                                    ),
                                  ),
                                );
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
                          ),
                        if (status == 2 && note.isNotEmpty)
                          Align(
                            alignment: Alignment.bottomRight,
                            child: Padding(
                              padding: const EdgeInsets.only(top: 18, right: 4),
                              child: Text('หมายเหตุ: $note',
                                  style: const TextStyle(
                                      color: Colors.red,
                                      fontSize: 15,
                                      fontWeight: FontWeight.bold),
                                  textAlign: TextAlign.right),
                            ),
                          ),
                        // เพิ่มปุ่มยกเลิกคำขอเมื่อ status == 0
                        if (status == 0)
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton(
                              onPressed: () async {
                                // ลบทุก order ใน ordersGroup (DELETE)
                                bool allSuccess = true;
                                for (final o in ordersGroup) {
                                  final orderOrgId =
                                      o['order_organizations_id']?.toString() ??
                                          '';
                                  if (orderOrgId.isEmpty) continue;
                                  final url =
                                      '${ApiConfig.baseUrl}/oder_organizations.php';
                                  final response = await http.post(
                                    Uri.parse(url),
                                    headers: {
                                      'Content-Type': 'application/json'
                                    },
                                    body:
                                        '{"order_organizations_id":$orderOrgId,"_method":"DELETE"}',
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
                                              ? 'ยกเลิกคำขอแล้ว'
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
                                              Navigator.of(context)
                                                  .pushAndRemoveUntil(
                                                MaterialPageRoute(
                                                  builder: (context) =>
                                                      OderOrganizationScreen(
                                                    organizationId:
                                                        organizationId,
                                                    email: email,
                                                  ),
                                                ),
                                                (route) => false,
                                              );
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
                              child: const Text(
                                'ยกเลิกคำขอ',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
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
          Text('$label : ',
              style: const TextStyle(fontSize: 16, color: Colors.black87)),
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
