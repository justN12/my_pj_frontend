import 'dart:convert';
import '../config/api_config.dart';
import 'oder_restaurant_detail.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

class RestaurantStatementScreen extends StatefulWidget {
  final String restaurantId;
  final String email;

  const RestaurantStatementScreen({
    Key? key,
    required this.restaurantId,
    required this.email,
  }) : super(key: key);

  @override
  State<RestaurantStatementScreen> createState() =>
      _RestaurantStatementScreenState();
}

class _RestaurantStatementScreenState extends State<RestaurantStatementScreen> {
  bool isLoading = true;
  List<List<Map<String, dynamic>>> groupedOrders = [];
  double totalIncome = 0;
  double totalSavedWaste = 0;
  int _selectedFilter = 0; // 0=รายวัน, 1=รายเดือน, 2=รายปี
  int? _selectedMonth;
  int? _selectedYear;
  DateTime _now = DateTime.now();
  DateTimeRange? _selectedDateRange; // เพิ่มตัวแปรช่วงวันที่

  List<String> thaiMonths = [
    'มกราคม',
    'กุมภาพันธ์',
    'มีนาคม',
    'เมษายน',
    'พฤษภาคม',
    'มิถุนายน',
    'กรกฎาคม',
    'สิงหาคม',
    'กันยายน',
    'ตุลาคม',
    'พฤศจิกายน',
    'ธันวาคม'
  ];
  List<int> yearList = List.generate(5, (i) => DateTime.now().year - i);

  @override
  void initState() {
    super.initState();
    fetchOrderSummary();
  }

  Future<void> fetchOrderSummary() async {
    setState(() {
      isLoading = true;
    });
    try {
      // --- ดึง order_user.php ---
      final urlUser = Uri.parse(
          '${ApiConfig.baseUrl}${ApiConfig.orderUser}?restaurant_id=${widget.restaurantId}');
      final responseUser = await http.get(urlUser, headers: ApiConfig.headers);

      // --- ดึง oder_organizations.php ---
      final urlOrg = Uri.parse(
          '${ApiConfig.baseUrl}oder_organizations.php?restaurant_id=${widget.restaurantId}');
      final responseOrg = await http.get(urlOrg, headers: ApiConfig.headers);

      List<dynamic> rawOrders = [];
      if (responseUser.statusCode == 200) {
        final data = json.decode(responseUser.body);
        if (data['success'] == true && data['data'] is List) {
          rawOrders.addAll(data['data']);
        }
      }
      if (responseOrg.statusCode == 200) {
        final data = json.decode(responseOrg.body);
        if (data['success'] == true && data['data'] is List) {
          rawOrders.addAll(data['data']);
        }
      }

      double income = 0;
      double savedWaste = 0;
      Map<String, List<Map<String, dynamic>>> grouped = {};
      for (final order in rawOrders) {
        final orderInfo = order['order_info'] ?? {};
        final post = order['post'] ?? {};
        final status = orderInfo['status'];
        if (status == 3 || status == '3') {
          final orderNb = orderInfo['order_nb']?.toString() ?? '';
          if (orderNb.isNotEmpty) {
            grouped.putIfAbsent(orderNb, () => []).add(order);
          }
          final priceSpecial =
              double.tryParse(post['price_special']?.toString() ?? '0') ?? 0;
          final qty =
              int.tryParse(orderInfo['post_quantity']?.toString() ?? '1') ?? 1;
          final savedWasteVal =
              double.tryParse(post['saved_waste']?.toString() ?? '0') ?? 0;
          income += priceSpecial * qty;
          savedWaste += savedWasteVal * qty;
        }
      }
      setState(() {
        groupedOrders = grouped.values.toList();
        totalIncome = income;
        totalSavedWaste = savedWaste;
        isLoading = false;
      });
    } catch (e) {
      setState(() {
        groupedOrders = [];
        totalIncome = 0;
        totalSavedWaste = 0;
        isLoading = false;
      });
    }
  }

  List<List<Map<String, dynamic>>> get filteredGroups {
    final now = DateTime.now();
    if (_selectedDateRange != null) {
      // กรองตามช่วงวันที่ที่เลือก
      return groupedOrders.where((group) {
        final orderInfo = group.first['order_info'] ?? {};
        final completeDateStr =
            orderInfo['oder_complete_date']?.toString() ?? '';
        DateTime? dt;
        if (completeDateStr.isNotEmpty) {
          try {
            if (completeDateStr.contains('-')) {
              dt = DateTime.parse(completeDateStr);
            } else {
              final parts = completeDateStr.split(' ');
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
          } catch (_) {}
        }
        return dt != null &&
            dt.isAfter(
                _selectedDateRange!.start.subtract(const Duration(days: 1))) &&
            dt.isBefore(_selectedDateRange!.end.add(const Duration(days: 1)));
      }).toList();
    } else if (_selectedFilter == 0) {
      // รายวัน: ใช้ oder_complete_date ตรงกับวันที่ปัจจุบัน
      return groupedOrders.where((group) {
        final orderInfo = group.first['order_info'] ?? {};
        final completeDateStr =
            orderInfo['oder_complete_date']?.toString() ?? '';
        DateTime? dt;
        if (completeDateStr.isNotEmpty) {
          try {
            if (completeDateStr.contains('-')) {
              dt = DateTime.parse(completeDateStr);
            } else {
              final parts = completeDateStr.split(' ');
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
          } catch (_) {}
        }
        return dt != null &&
            dt.year == now.year &&
            dt.month == now.month &&
            dt.day == now.day;
      }).toList();
    } else if (_selectedFilter == 1) {
      // รายเดือน
      int month = _selectedMonth ?? now.month;
      int year = _selectedYear ?? now.year;
      return groupedOrders.where((group) {
        final orderInfo = group.first['order_info'] ?? {};
        final oderDate = orderInfo['oder_date']?.toString() ?? '';
        DateTime? dt = _parseDate(oderDate);
        return dt != null && dt.year == year && dt.month == month;
      }).toList();
    } else {
      // รายปี
      int year = _selectedYear ?? now.year;
      return groupedOrders.where((group) {
        final orderInfo = group.first['order_info'] ?? {};
        final oderDate = orderInfo['oder_date']?.toString() ?? '';
        DateTime? dt = _parseDate(oderDate);
        return dt != null && dt.year == year;
      }).toList();
    }
  }

  DateTime? _parseDate(String oderDate) {
    if (oderDate.length >= 16) {
      try {
        if (oderDate.contains('-')) {
          return DateTime.parse(oderDate);
        } else {
          final parts = oderDate.split(' ');
          final dateParts = parts[0].split('/');
          final timeParts =
              parts.length > 1 ? parts[1].split(':') : ['00', '00', '00'];
          return DateTime(
            int.parse(dateParts[2]),
            int.parse(dateParts[1]),
            int.parse(dateParts[0]),
            int.parse(timeParts[0]),
            int.parse(timeParts[1]),
            timeParts.length > 2 ? int.parse(timeParts[2]) : 0,
          );
        }
      } catch (_) {}
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    // คำนวณยอดรวมตามตัวกรอง
    double filteredIncome = 0;
    double filteredSavedWaste = 0;
    for (final group in filteredGroups) {
      for (final order in group) {
        final post = order['post'] ?? {};
        final orderInfo = order['order_info'] ?? {};
        final priceSpecial =
            double.tryParse(post['price_special']?.toString() ?? '0') ?? 0;
        final qty =
            int.tryParse(orderInfo['post_quantity']?.toString() ?? '1') ?? 1;
        final savedWasteVal =
            double.tryParse(post['saved_waste']?.toString() ?? '0') ?? 0;
        filteredIncome += priceSpecial * qty;
        filteredSavedWaste += savedWasteVal * qty;
      }
    }
    return Scaffold(
      appBar: AppBar(
        title: const Text('รายงานยอดขาย',
            style: TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 0.5,
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: double.infinity,
                  margin:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                  padding:
                      const EdgeInsets.symmetric(vertical: 18, horizontal: 20),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [Colors.deepOrange, Colors.orangeAccent],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('ยอดขายรวม',
                                    style: TextStyle(
                                        fontSize: 15,
                                        color: Colors.white.withOpacity(0.9))),
                                Text('฿${filteredIncome.toStringAsFixed(0)}',
                                    style: TextStyle(
                                        fontSize: 22,
                                        color: Colors.white,
                                        fontWeight: FontWeight.bold)),
                                const SizedBox(height: 8),
                                Text('ลดขยะอาหารรวม',
                                    style: TextStyle(
                                        fontSize: 15,
                                        color: Colors.white.withOpacity(0.9))),
                                Text(
                                    '${filteredSavedWaste.toStringAsFixed(2)} กิโลกรัม',
                                    style: TextStyle(
                                        fontSize: 22,
                                        color: Colors.white,
                                        fontWeight: FontWeight.bold)),
                              ],
                            ),
                          ),
                          Column(
                            children: [
                              _buildFilterButton(0, 'รายวัน'),
                              const SizedBox(height: 6),
                              _buildFilterButton(1, 'รายเดือน'),
                              const SizedBox(height: 6),
                              _buildFilterButton(2, 'รายปี'),
                            ],
                          ),
                        ],
                      ),
                      // ปุ่มเลือกช่วงวันที่ใน card
                      const SizedBox(height: 12),
                      InkWell(
                        onTap: () async {
                          final picked = await showDateRangePicker(
                            context: context,
                            firstDate: DateTime(DateTime.now().year - 5),
                            lastDate:
                                DateTime.now().add(const Duration(days: 1)),
                            initialDateRange: _selectedDateRange,
                            builder: (context, child) {
                              return Theme(
                                data: ThemeData.light().copyWith(
                                  colorScheme: const ColorScheme.light(
                                    primary: Colors.deepOrange,
                                    onPrimary: Colors.white,
                                    surface: Colors.white,
                                    onSurface: Colors.black,
                                  ),
                                ),
                                child: child!,
                              );
                            },
                          );
                          if (picked != null) {
                            setState(() {
                              _selectedDateRange = picked;
                              _selectedFilter = -1; // disable filter
                            });
                          }
                        },
                        borderRadius: BorderRadius.circular(8),
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          decoration: BoxDecoration(
                            color: Colors.grey[200],
                            borderRadius: BorderRadius.circular(8),
                            border:
                                Border.all(color: Colors.deepOrange, width: 1),
                          ),
                          child: Center(
                            child: Text(
                              _selectedDateRange == null
                                  ? 'เลือกช่วงวันที่ - ถึงวันที่'
                                  : 'ช่วงวันที่: ${_selectedDateRange!.start.day}/${_selectedDateRange!.start.month}/${_selectedDateRange!.start.year} - ${_selectedDateRange!.end.day}/${_selectedDateRange!.end.month}/${_selectedDateRange!.end.year}',
                              style: TextStyle(
                                color: Colors.deepOrange,
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                // เพิ่มบรรทัดนี้: แสดง "รายการทั้งหมด xx รายการ" มุมขวาใต้การ์ดสรุป
                Padding(
                  padding: const EdgeInsets.only(right: 24, top: 4, bottom: 4),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Text(
                        'ทั้งหมด ${filteredGroups.fold<int>(0, (sum, group) => sum + group.length)} รายการ',
                        style: TextStyle(
                          fontSize: 15,
                          color: Colors.grey[700],
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: filteredGroups.isEmpty
                      ? Center(
                          child: Text('ยังไม่มีรายการสำเร็จ',
                              style: TextStyle(
                                  fontSize: 18, color: Colors.grey[600])))
                      : ListView.builder(
                          itemCount: filteredGroups.length,
                          itemBuilder: (context, index) {
                            final group = filteredGroups[index];
                            return InkWell(
                              borderRadius: BorderRadius.circular(14),
                              onTap: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (context) =>
                                        OderRestaurantDetailScreen(
                                      order: group.first,
                                      restaurantId: widget.restaurantId,
                                      email: widget.email,
                                    ),
                                    settings: RouteSettings(
                                      arguments: {
                                        'ordersGroup': group,
                                      },
                                    ),
                                  ),
                                );
                              },
                              child: _buildOrderGroupItem(group),
                            );
                          },
                        ),
                ),
              ],
            ),
    );
  }

  Widget _buildFilterButton(int value, String label) {
    final bool selected =
        _selectedFilter == value && _selectedDateRange == null;
    return SizedBox(
      width: 100,
      height: 32,
      child: TextButton(
        onPressed: () async {
          if (value == 1) {
            // รายเดือน
            int initialMonth = _selectedMonth ?? DateTime.now().month;
            int? pickedMonth = await showDialog<int>(
              context: context,
              builder: (context) {
                ScrollController scrollController = ScrollController(
                    initialScrollOffset: (initialMonth - 1) * 48.0);
                return AlertDialog(
                  title: const Text('เลือกเดือน'),
                  content: SizedBox(
                    width: double.maxFinite,
                    height: 300,
                    child: ListView.builder(
                      controller: scrollController,
                      itemCount: 12,
                      itemBuilder: (context, i) {
                        return ListTile(
                          title: Text(thaiMonths[i]),
                          selected: i + 1 == initialMonth,
                          selectedTileColor: Colors.orange.withOpacity(0.1),
                          onTap: () => Navigator.pop(context, i + 1),
                        );
                      },
                    ),
                  ),
                );
              },
            );
            if (pickedMonth != null) {
              setState(() {
                _selectedFilter = value;
                _selectedMonth = pickedMonth;
                _selectedYear = DateTime.now().year;
                _selectedDateRange = null; // รีเซ็ตช่วงวันที่
              });
            }
          } else if (value == 2) {
            // รายปี
            int? pickedYear = await showDialog<int>(
              context: context,
              builder: (context) {
                return SimpleDialog(
                  title: const Text('เลือกปี'),
                  children: yearList
                      .map((y) => SimpleDialogOption(
                            onPressed: () => Navigator.pop(context, y),
                            child: Text(y.toString()),
                          ))
                      .toList(),
                );
              },
            );
            if (pickedYear != null) {
              setState(() {
                _selectedFilter = value;
                _selectedYear = pickedYear;
                _selectedMonth = null;
                _selectedDateRange = null; // รีเซ็ตช่วงวันที่
              });
            }
          } else {
            setState(() {
              _selectedFilter = value;
              _selectedMonth = null;
              _selectedYear = null;
              _selectedDateRange = null; // รีเซ็ตช่วงวันที่
            });
          }
        },
        style: TextButton.styleFrom(
          backgroundColor: selected ? Colors.deepOrange : Colors.white,
          foregroundColor: selected ? Colors.white : Colors.deepOrange,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
        child: Text(
          value == 1 && _selectedMonth != null
              ? '${thaiMonths[_selectedMonth! - 1]}'
              : value == 2 && _selectedYear != null
                  ? '${_selectedYear}'
                  : label,
          style: TextStyle(
            color: selected ? Colors.white : Colors.deepOrange,
            fontWeight: FontWeight.bold,
            fontSize: 13,
          ),
        ),
      ),
    );
  }

  Widget _buildOrderGroupItem(List<Map<String, dynamic>> group) {
    final firstOrder = group.first;
    final user = firstOrder['user'] ?? {};
    final userName = user['user_name']?.toString() ?? '-';
    final userSurname = user['user_surname']?.toString() ?? '-';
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
    double totalSavedWasteGroup = group.fold(0, (sum, order) {
      final post = order['post'] ?? {};
      final qty = (order['order_info']?['post_quantity'] ?? 1);
      final savedWasteVal =
          double.tryParse(post['saved_waste']?.toString() ?? '0') ?? 0;
      return sum +
          savedWasteVal *
              (qty is int ? qty : int.tryParse(qty.toString()) ?? 1);
    });

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.grey[200]!),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'โดย $userName $userSurname',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                    color: Colors.black87,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Colors.deepOrange, Colors.orangeAccent],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  'ลดขยะ ${totalSavedWasteGroup.toStringAsFixed(2)} กก.',
                  style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 13),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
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
              padding: EdgeInsets.only(bottom: i < group.length - 1 ? 10 : 0),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 54,
                    height: 54,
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
                            color: Colors.black87,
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
    );
  }
}
