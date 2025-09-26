import 'dart:convert';
import '../config/api_config.dart';
import 'package:flutter/material.dart';
import 'oder_organization_detail.dart';
import 'package:http/http.dart' as http;

class BasketOrganizationScreen extends StatefulWidget {
  final String organizationId;
  final VoidCallback? onCartChanged;

  const BasketOrganizationScreen(
      {Key? key, required this.organizationId, this.onCartChanged})
      : super(key: key);

  @override
  State<BasketOrganizationScreen> createState() =>
      _BasketOrganizationScreenState();
}

class _BasketOrganizationScreenState extends State<BasketOrganizationScreen> {
  String selectedFilter = 'ทั้งหมด';
  final List<String> filterOptions = ['ทั้งหมด', 'ฟรี', 'ลดราคา'];
  Set<int> selectedItems = <int>{};
  List<OrgCartItem>? _cachedCartItems;
  Future<List<OrgCartItem>>? _future;

  @override
  void initState() {
    super.initState();
    _future = fetchBasketItems();
  }

  void _toggleItemSelection(int itemId) {
    setState(() {
      if (selectedItems.contains(itemId)) {
        selectedItems.remove(itemId);
      } else {
        selectedItems.add(itemId);
      }
    });
  }

  Future<List<OrgCartItem>> fetchBasketItems() async {
    final response = await http.get(
      Uri.parse(
          '${ApiConfig.baseUrl}basket_organization.php?organizations_id=${widget.organizationId}'),
      headers: ApiConfig.headers,
    );
    if (response.statusCode == 200) {
      final decoded = json.decode(response.body);
      List<OrgCartItem> cartItems;
      if (decoded is Map && decoded.containsKey('data')) {
        final List<dynamic> data = decoded['data'];
        cartItems = data.map((item) => OrgCartItem.fromJson(item)).toList();
      } else if (decoded is List) {
        cartItems = decoded.map((item) => OrgCartItem.fromJson(item)).toList();
      } else {
        throw Exception('รูปแบบข้อมูลไม่ถูกต้อง');
      }

      List<OrgCartItem> validItems = [];
      for (final item in cartItems) {
        bool isExpired = false;
        try {
          final expStr = item.expirationDate;
          if (expStr.isNotEmpty) {
            DateTime? expDate;
            if (expStr.contains('-')) {
              expDate = DateTime.tryParse(expStr);
            } else if (expStr.contains('/')) {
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
                expDate = DateTime(year, month, day, hour, minute, second);
              }
            }
            if (expDate != null && !expDate.isAfter(DateTime.now())) {
              isExpired = true;
            }
          }
        } catch (_) {}

        if (item.availableQuantity == 0 || isExpired) {
          await deleteBasketItem(item.id);
        } else {
          validItems.add(item);
        }
      }

      await _validateAndUpdateCartQuantities(validItems);

      return validItems;
    } else {
      throw Exception('Failed to load basket items: ${response.statusCode}');
    }
  }

  Future<void> _validateAndUpdateCartQuantities(
      List<OrgCartItem> cartItems) async {
    List<Future<void>> updateTasks = [];
    for (OrgCartItem item in cartItems) {
      if (item.quantity > item.availableQuantity) {
        updateTasks.add(_updateBasketQuantity(item.id, item.availableQuantity));
        int index = cartItems.indexOf(item);
        if (index != -1) {
          cartItems[index] = item.copyWith(quantity: item.availableQuantity);
        }
      }
    }
    if (updateTasks.isNotEmpty) {
      await Future.wait(updateTasks);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('ปรับจำนวนบางรายการในตะกราตามจำนวนคงเหลือแล้ว'),
            backgroundColor: Colors.orange,
            duration: Duration(seconds: 3),
          ),
        );
      }
    }
  }

  Future<bool> _updateBasketQuantity(int basketOrgId, int newQuantity) async {
    final url = '${ApiConfig.baseUrl}basket_organization_add.php';
    try {
      final response = await http.post(
        Uri.parse(url),
        headers: {
          'Content-Type': 'application/x-www-form-urlencoded',
        },
        body: {
          'basket_org_id': basketOrgId.toString(),
          'food_quantity': newQuantity.toString(),
          'action': 'update_quantity',
        },
      );
      return response.statusCode == 200;
    } catch (e) {
      print('Error updating basket quantity: $e');
      return false;
    }
  }

  Future<void> deleteBasketItem(int basketOrgId) async {
    final url = '${ApiConfig.baseUrl}basket_organization_add.php';
    try {
      final response = await http.post(
        Uri.parse(url),
        headers: {
          'Content-Type': 'application/x-www-form-urlencoded',
        },
        body: {
          'basket_org_id': basketOrgId.toString(),
          'action': 'delete',
        },
      );
      if (response.statusCode == 200) {
        setState(() {
          _cachedCartItems?.removeWhere((item) => item.id == basketOrgId);
          selectedItems.remove(basketOrgId);
        });
        if (widget.onCartChanged != null) widget.onCartChanged!();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('ลบรายการออกจากตะกร้าองค์กรสำเร็จ'),
            backgroundColor: Colors.green,
            duration: const Duration(seconds: 2),
          ),
        );
      } else {
        print('ลบไม่สำเร็จ: ${response.body}');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'เกิดข้อผิดพลาดในการลบรายการ\n${response.body}',
              style: const TextStyle(color: Colors.white),
            ),
            backgroundColor: const Color(0xFFFF4C4C),
            duration: const Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      print('เกิดข้อผิดพลาดในการลบ: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('เกิดข้อผิดพลาดในการลบรายการ'),
          backgroundColor: const Color(0xFFFF4C4C),
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  List<OrgCartItem> _applyFilter(List<OrgCartItem> items) {
    switch (selectedFilter) {
      case 'ฟรี':
        return items.where((item) => item.discountPrice == 0).toList();
      case 'ลดราคา':
        return items.where((item) => item.discountPrice > 0).toList();
      default:
        return items;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios, color: Colors.black),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'ตะกร้าองค์กร',
          style: TextStyle(
            color: Colors.black,
            fontSize: 18,
            fontWeight: FontWeight.w600,
          ),
        ),
        centerTitle: false,
      ),
      body: FutureBuilder<List<OrgCartItem>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(child: Text('เกิดข้อผิดพลาด: ${snapshot.error}'));
          }

          if (snapshot.hasData && _cachedCartItems == null) {
            _cachedCartItems = snapshot.data!;
          }

          final cartItems = _cachedCartItems ?? [];
          double totalPrice = cartItems
              .where((item) => selectedItems.contains(item.id))
              .fold(0, (sum, item) => sum + item.discountPrice * item.quantity);
          int totalItems = cartItems
              .where((item) => selectedItems.contains(item.id))
              .fold(0, (sum, item) => sum + item.quantity);

          final filteredItems = _applyFilter(cartItems);

          final Map<String, List<OrgCartItem>> groupedByStore = {};
          for (final item in filteredItems) {
            groupedByStore.putIfAbsent(item.store, () => []).add(item);
          }

          return _buildGroupedCartContent(
              groupedByStore, totalPrice, totalItems);
        },
      ),
    );
  }

  Widget _buildGroupedCartContent(Map<String, List<OrgCartItem>> groupedByStore,
      double totalPrice, int totalItems) {
    int totalAllItems = groupedByStore.values
        .expand((v) => v)
        .fold(0, (sum, item) => sum + item.quantity);

    return Column(
      children: [
        Container(
          color: Colors.white,
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              const Spacer(),
              Text(
                'ทั้งหมด ${groupedByStore.values.expand((v) => v).fold(0, (sum, item) => sum + item.quantity)} ชิ้น',
                style: TextStyle(
                  fontSize: 14,
                  color: Colors.grey[600],
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: groupedByStore.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.shopping_cart_outlined,
                        size: 64,
                        color: Colors.grey[400],
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'ตะกร้าองค์กรว่างเปล่า',
                        style: TextStyle(
                          fontSize: 18,
                          color: Colors.grey[600],
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.all(0),
                  children: groupedByStore.entries.map((entry) {
                    final storeName = entry.key;
                    final items = entry.value;
                    final allSelected =
                        items.every((item) => selectedItems.contains(item.id));
                    return Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.04),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 8),
                            child: Row(
                              children: [
                                GestureDetector(
                                  onTap: () {
                                    setState(() {
                                      if (allSelected) {
                                        for (final item in items) {
                                          selectedItems.remove(item.id);
                                        }
                                      } else {
                                        for (final item in items) {
                                          selectedItems.add(item.id);
                                        }
                                      }
                                    });
                                  },
                                  child: Container(
                                    width: 20,
                                    height: 20,
                                    decoration: BoxDecoration(
                                      color: allSelected
                                          ? Colors.orange
                                          : Colors.transparent,
                                      border: Border.all(
                                        color: allSelected
                                            ? Colors.orange
                                            : Colors.grey[400]!,
                                        width: 1,
                                      ),
                                      borderRadius: BorderRadius.circular(3),
                                    ),
                                    child: allSelected
                                        ? const Icon(Icons.check,
                                            color: Colors.white, size: 14)
                                        : null,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                RichText(
                                  text: TextSpan(
                                    children: [
                                      TextSpan(
                                        text: 'จากร้าน ',
                                        style: TextStyle(
                                          color: Colors.grey[600],
                                          fontWeight: FontWeight.bold,
                                          fontSize: 16,
                                        ),
                                      ),
                                      TextSpan(
                                        text: storeName,
                                        style: const TextStyle(
                                          color: Colors.black,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 16,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const Spacer(),
                              ],
                            ),
                          ),
                          ...items.map((item) => _buildCartItem(item)).toList(),
                        ],
                      ),
                    );
                  }).toList(),
                ),
        ),
        Container(
          color: Colors.white,
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              GestureDetector(
                onTap: () {
                  setState(() {
                    final allIds = groupedByStore.values
                        .expand((v) => v)
                        .map((item) => item.id)
                        .toSet();
                    if (selectedItems.length == allIds.length) {
                      selectedItems.clear();
                    } else {
                      selectedItems = allIds;
                    }
                  });
                },
                child: Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    color: selectedItems.length ==
                            groupedByStore.values.expand((v) => v).length
                        ? Colors.orange
                        : Colors.grey[300],
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: selectedItems.length ==
                          groupedByStore.values.expand((v) => v).length
                      ? const Icon(Icons.check, color: Colors.white, size: 16)
                      : null,
                ),
              ),
              const SizedBox(width: 12),
              const Text(
                'ทั้งหมด',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const Spacer(),
              Text(
                'รวม ${selectedItems.isEmpty ? "฿ 0" : (totalPrice == 0 ? "ฟรี" : "฿${totalPrice.toStringAsFixed(0)}")}',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(width: 16),
              GestureDetector(
                onTap: selectedItems.isEmpty
                    ? null
                    : () {
                        _showPickUpTimeSheet(
                            context, selectedItems, _cachedCartItems ?? []);
                      },
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                  decoration: BoxDecoration(
                    color: selectedItems.isEmpty
                        ? Colors.grey[400]
                        : Colors.orange[400],
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    'ยืนยันคำขอ (${selectedItems.length})',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildCartItem(OrgCartItem item) {
    final isSelected = selectedItems.contains(item.id);
    final bool isQuantityAdjusted = item.quantity < item.availableQuantity;

    String imageUrl = '';
    if (item.imgPaths.isNotEmpty) {
      imageUrl = item.imgPaths[0];
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 1),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(
          bottom: BorderSide(
            color: Colors.grey[200]!,
            width: 1,
          ),
        ),
      ),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => _toggleItemSelection(item.id),
            child: Container(
              width: 20,
              height: 20,
              decoration: BoxDecoration(
                color: isSelected ? Colors.orange : Colors.transparent,
                border: Border.all(
                  color: isSelected ? Colors.orange : Colors.grey[400]!,
                  width: 1,
                ),
                borderRadius: BorderRadius.circular(3),
              ),
              child: isSelected
                  ? const Icon(Icons.check, color: Colors.white, size: 14)
                  : null,
            ),
          ),
          const SizedBox(width: 12),
          Container(
            width: 100,
            height: 100,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.08),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: imageUrl.isNotEmpty
                  ? Image.network(
                      ApiConfig.baseUrl + imageUrl,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) => Container(
                        color: Colors.grey[200],
                        child: Icon(Icons.fastfood,
                            color: Colors.grey[400], size: 40),
                      ),
                    )
                  : Container(
                      color: Colors.grey[200],
                      child: Icon(Icons.fastfood,
                          color: Colors.grey[400], size: 40),
                    ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.name,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: Colors.black,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                Text(
                  'คงเหลือ ${item.availableQuantity} ชิ้น',
                  style: TextStyle(
                    fontSize: 12,
                    color: item.availableQuantity <= 0
                        ? Colors.red[600]
                        : Colors.orange[600],
                    fontWeight: FontWeight.w500,
                  ),
                ),
                if (isQuantityAdjusted) ...[
                  const SizedBox(height: 2),
                  Text(
                    'จำนวนถูกปรับตามสต็อกคงเหลือ',
                    style: TextStyle(
                      fontSize: 11,
                      color: const Color.fromARGB(255, 230, 13, 13),
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                Row(
                  children: [
                    Text(
                      item.discountPrice == 0
                          ? 'ฟรี'
                          : '฿${(item.discountPrice * item.quantity).toStringAsFixed(0)}',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Color.fromARGB(255, 13, 146, 20),
                      ),
                    ),
                    const Spacer(),
                    Container(
                      decoration: BoxDecoration(
                        color: item.availableQuantity <= 0
                            ? Colors.red[50]
                            : Colors.grey[100],
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                            color: item.availableQuantity <= 0
                                ? Colors.red[300]!
                                : Colors.grey[300]!),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          GestureDetector(
                            onTap: () async {
                              if (item.quantity > 1) {
                                final success = await _updateBasketQuantity(
                                    item.id, item.quantity - 1);
                                if (success) {
                                  setState(() {
                                    if (_cachedCartItems != null) {
                                      final idx = _cachedCartItems!
                                          .indexWhere((i) => i.id == item.id);
                                      if (idx != -1) {
                                        _cachedCartItems![idx] = item.copyWith(
                                            quantity: item.quantity - 1);
                                      }
                                    }
                                  });
                                } else {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                        content: Text('อัปเดตจำนวนไม่สำเร็จ'),
                                        backgroundColor: Colors.red),
                                  );
                                }
                              } else if (item.quantity == 1) {
                                final confirm = await showDialog<bool>(
                                  context: context,
                                  builder: (context) => AlertDialog(
                                    title: const Text('ลบรายการออกจากตะกร้า'),
                                    content: const Text(
                                        'คุณต้องการลบรายการนี้ออกจากตะกร้าใช่หรือไม่?'),
                                    actions: [
                                      TextButton(
                                        onPressed: () =>
                                            Navigator.of(context).pop(false),
                                        child: const Text('ยกเลิก'),
                                      ),
                                      TextButton(
                                        onPressed: () =>
                                            Navigator.of(context).pop(true),
                                        child: const Text('ตกลง'),
                                      ),
                                    ],
                                  ),
                                );
                                if (confirm == true) {
                                  await deleteBasketItem(item.id);
                                }
                              }
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 6),
                              child: Text(
                                '-',
                                style: TextStyle(
                                  fontSize: 22,
                                  color: item.quantity > 1
                                      ? Colors.black
                                      : Colors.red,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            child: Text(
                              '${item.quantity}',
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          GestureDetector(
                            onTap: item.quantity < item.availableQuantity
                                ? () async {
                                    final success = await _updateBasketQuantity(
                                        item.id, item.quantity + 1);
                                    if (success) {
                                      setState(() {
                                        if (_cachedCartItems != null) {
                                          final idx = _cachedCartItems!
                                              .indexWhere(
                                                  (i) => i.id == item.id);
                                          if (idx != -1) {
                                            _cachedCartItems![idx] =
                                                item.copyWith(
                                                    quantity:
                                                        item.quantity + 1);
                                          }
                                        }
                                      });
                                    } else {
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
                                        const SnackBar(
                                            content:
                                                Text('อัปเดตจำนวนไม่สำเร็จ'),
                                            backgroundColor: Colors.red),
                                      );
                                    }
                                  }
                                : null,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 6),
                              child: Text(
                                '+',
                                style: TextStyle(
                                  fontSize: 22,
                                  color: item.quantity < item.availableQuantity
                                      ? Colors.black
                                      : Colors.grey,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                        ],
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
  }

  // เพิ่มฟังก์ชันสำหรับยืนยันคำขอแบบกลุ่ม
  Future<void> _submitBasketOrganizationOrder(Set<int> selectedItems,
      List<OrgCartItem> cartItems, TimeOfDay pickUpTime) async {
    final url = '${ApiConfig.baseUrl}oder_organizations.php';
    final organizationId = widget.organizationId;
    final pickUpTimeStr =
        '${pickUpTime.hour.toString().padLeft(2, '0')}:${pickUpTime.minute.toString().padLeft(2, '0')}:00';

    // --- ดึง order_nb ล่าสุดจาก backend ---
    int orderNb = 1;
    try {
      final orderNbResp = await http.get(
        Uri.parse(url),
        headers: {'Content-Type': 'application/json'},
      );
      if (orderNbResp.statusCode == 200) {
        final orderNbJson = json.decode(orderNbResp.body);
        if (orderNbJson is Map &&
            orderNbJson['data'] is List &&
            orderNbJson['data'].isNotEmpty) {
          final orders = orderNbJson['data'] as List;
          final orderNbList = orders
              .map((o) => o['order_info']?['order_nb'])
              .where((nb) => nb != null)
              .map((nb) => int.tryParse(nb.toString()) ?? 0)
              .toList();
          if (orderNbList.isNotEmpty) {
            orderNb = (orderNbList.reduce((a, b) => a > b ? a : b)) + 1;
          }
        }
      }
    } catch (_) {}

    bool allSuccess = true;
    String message = '';
    List<int> createdOrderOrgIds = [];
    for (final item
        in cartItems.where((item) => selectedItems.contains(item.id))) {
      final postId = item.postId.toString();
      final restaurantId = item.restaurantId.toString();

      try {
        final response = await http.post(
          Uri.parse(url),
          headers: {
            'Content-Type': 'application/x-www-form-urlencoded',
          },
          body: {
            'organizations_id': organizationId,
            'restaurant_id': restaurantId,
            'post_id': postId,
            'post_quantity': item.quantity.toString(),
            'pick_up_time': pickUpTimeStr,
            'order_nb': orderNb.toString(),
          },
        );
        if (response.statusCode == 201 || response.statusCode == 200) {
          // --- ลบรายการออกจากตะกร้า (basket_organization.php) หลังยืนยันคำขอ ---
          final delUrl = '${ApiConfig.baseUrl}basket_organization.php';
          await http.post(
            Uri.parse(delUrl),
            headers: {
              'Content-Type': 'application/x-www-form-urlencoded',
            },
            body: {
              'action': 'delete_by_org_post',
              'organizations_id': organizationId,
              'post_id': postId,
            },
          );
          // ...existing code for createdOrderOrgIds...
          try {
            final respJson = json.decode(response.body);
            if (respJson is Map &&
                respJson.containsKey('order_organizations_id')) {
              createdOrderOrgIds.add(
                respJson['order_organizations_id'] is int
                    ? respJson['order_organizations_id']
                    : int.tryParse(
                            respJson['order_organizations_id'].toString()) ??
                        0,
              );
            }
          } catch (_) {}
        } else {
          allSuccess = false;
          try {
            final jsonResp = json.decode(response.body);
            if (jsonResp is Map && jsonResp.containsKey('message')) {
              message = jsonResp['message'].toString();
            }
          } catch (_) {
            message = 'เกิดข้อผิดพลาดในการส่งคำขอ';
          }
        }
      } catch (e) {
        allSuccess = false;
        message = 'เกิดข้อผิดพลาดในการเชื่อมต่อ';
      }
    }

    // --- ดึงข้อมูล order ทั้งกลุ่มที่มี order_nb เดียวกัน ---
    List<Map<String, dynamic>> ordersGroup = [];
    try {
      final ordersResp = await http.get(
        Uri.parse(
            '${ApiConfig.baseUrl}oder_organizations.php?organizations_id=$organizationId'),
        headers: ApiConfig.headers,
      );
      if (ordersResp.statusCode == 200) {
        final ordersJson = json.decode(ordersResp.body);
        if (ordersJson is Map &&
            ordersJson['data'] is List &&
            ordersJson['data'].isNotEmpty) {
          final allOrders = List<Map<String, dynamic>>.from(ordersJson['data']);
          ordersGroup = allOrders.where((o) {
            final oOrderNb = o['order_info']?['order_nb']?.toString() ?? '';
            return oOrderNb == orderNb.toString();
          }).toList();
        }
      }
    } catch (_) {}

    setState(() {
      if (_cachedCartItems != null) {
        for (final item
            in cartItems.where((item) => selectedItems.contains(item.id))) {
          final idx = _cachedCartItems!.indexWhere((i) => i.id == item.id);
          if (idx != -1) {
            _cachedCartItems![idx] = item.copyWith(quantity: 0);
          }
        }
        _cachedCartItems!.removeWhere((item) => item.quantity == 0);
        selectedItems.clear();
      }
    });

    // --- แสดง dialog ยืนยันแบบเดียวกับ basket.dart ---
    _showConfirmOrderDialog(
        context, pickUpTime, allSuccess, message, ordersGroup);
  }

  void _showConfirmOrderDialog(BuildContext context, TimeOfDay selectedTime,
      [bool success = true,
      String message = '',
      List<Map<String, dynamic>> ordersGroup = const []]) {
    final timeStr =
        '${selectedTime.hour.toString().padLeft(2, '0')} : ${selectedTime.minute.toString().padLeft(2, '0')} น';
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        contentPadding:
            const EdgeInsets.symmetric(vertical: 32, horizontal: 24),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              success ? Icons.check_circle : Icons.error,
              color: success ? Colors.green : Colors.red,
              size: 72,
            ),
            const SizedBox(height: 12),
            Text(
              success ? 'ยืนยันคำขอ !' : 'เกิดข้อผิดพลาด',
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 22,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            Text(
              success
                  ? 'เวลาที่เข้ารับ: $timeStr'
                  : (message.isNotEmpty
                      ? message
                      : 'เกิดข้อผิดพลาดในการส่งคำขอ'),
              style: const TextStyle(
                color: Colors.black54,
                fontSize: 16,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () async {
                  Navigator.of(context).pop();

                  // --- Refresh floating cart badge everywhere ---
                  if (widget.onCartChanged != null) widget.onCartChanged!();

                  // --- Navigate to order details if success ---
                  if (success && ordersGroup.isNotEmpty) {
                    Navigator.of(context).pushReplacement(
                      MaterialPageRoute(
                        builder: (_) => OderOrganizationDetailScreen(
                          order: ordersGroup.first,
                          organizationId: widget.organizationId,
                          email: '', // ส่ง email ถ้ามี
                        ),
                        settings: RouteSettings(arguments: {
                          'ordersGroup': ordersGroup,
                        }),
                      ),
                    );
                  }
                },
                icon: const Icon(Icons.check, color: Colors.white),
                label: const Text(
                  'ตกลง',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.green,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // เพิ่มฟังก์ชันตรวจสอบสต็อกล่าสุดก่อนส่งคำขอ (เหมือน basket.dart)
  Future<bool> _preflightValidateStock(
      Set<int> selectedItems, List<OrgCartItem> cartItems) async {
    final Map<int, Map<int, int>> latestByRestaurant = {};
    final List<String> adjustedMessages = [];
    final Map<int, int> desiredByPost = {};
    final Map<int, int> postToRestaurant = {};
    final Map<int, String> postToName = {};

    Future<Map<int, int>> _fetchRestaurantPostsQuantities(
        int restaurantId) async {
      if (latestByRestaurant.containsKey(restaurantId)) {
        return latestByRestaurant[restaurantId]!;
      }
      final url =
          '${ApiConfig.baseUrl}${ApiConfig.getRestaurantPosts}?restaurant_id=$restaurantId';
      try {
        final resp = await http
            .get(Uri.parse(url), headers: {'Content-Type': 'application/json'});
        if (resp.statusCode == 200) {
          final body = jsonDecode(resp.body);
          if (body is Map && body['success'] == true && body['data'] is List) {
            final List data = body['data'];
            final Map<int, int> map = {};
            for (final p in data) {
              final m = Map<String, dynamic>.from(p as Map);
              final pid = int.tryParse(m['post_id']?.toString() ?? '') ?? -1;
              final qty =
                  int.tryParse(m['post_quantity']?.toString() ?? '') ?? 0;
              if (pid > 0) map[pid] = qty;
            }
            latestByRestaurant[restaurantId] = map;
            return map;
          }
        }
      } catch (_) {}
      latestByRestaurant[restaurantId] = {};
      return {};
    }

    for (final item in cartItems.where((i) => selectedItems.contains(i.id))) {
      final restaurantId = item.restaurantId;
      final postId = item.postId;
      desiredByPost[postId] = (desiredByPost[postId] ?? 0) + item.quantity;
      postToRestaurant[postId] = restaurantId;
      postToName[postId] = item.name;

      final latestMap = await _fetchRestaurantPostsQuantities(restaurantId);
      final latestAvailable = latestMap[postId];

      if (latestAvailable == null) continue;

      if (item.quantity > latestAvailable) {
        if (latestAvailable <= 0) {
          await deleteBasketItem(item.id);
          adjustedMessages.add('ลบ "${item.name}" ออก (สินค้าหมดแล้ว)');
        } else {
          final success = await _updateBasketQuantity(item.id, latestAvailable);
          if (success) {
            setState(() {
              if (_cachedCartItems != null) {
                final idx =
                    _cachedCartItems!.indexWhere((i) => i.id == item.id);
                if (idx != -1) {
                  _cachedCartItems![idx] =
                      item.copyWith(quantity: latestAvailable);
                }
              }
            });
            adjustedMessages.add(
                'ปรับจำนวน "${item.name}" เป็น $latestAvailable ชิ้น (คงเหลือล่าสุด)');
          }
        }
      }
    }

    if (adjustedMessages.isNotEmpty) {
      if (!mounted) return false;
      await showDialog(
        context: context,
        builder: (context) => AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Text('ปรับจำนวนตามสต็อกล่าสุด'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: adjustedMessages
                .map((msg) => Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Text(msg),
                    ))
                .toList(),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('ตกลง'),
            ),
          ],
        ),
      );
      return false;
    }

    // ตรวจสอบแบบรวม (post_quantity - จำนวนที่ถูกจองใน order_organizations)
    final Map<int, int> reservedByPost = {};
    try {
      final ordersResp = await http.get(
        Uri.parse(
            '${ApiConfig.baseUrl}oder_organizations.php?organizations_id=${widget.organizationId}'),
        headers: ApiConfig.headers,
      );
      if (ordersResp.statusCode == 200) {
        final ordersJson = jsonDecode(ordersResp.body);
        if (ordersJson is Map && ordersJson['data'] is List) {
          for (final e in ordersJson['data']) {
            final o = Map<String, dynamic>.from(e as Map);
            final post = o['post'] ?? {};
            final info = o['order_info'] ?? {};
            final pid = int.tryParse(
                    (post['post_id'] ?? info['post_id'] ?? '').toString()) ??
                -1;
            if (pid <= 0) continue;
            final status = int.tryParse(info['status']?.toString() ?? '0') ?? 0;
            if (status == 0 || status == 1) {
              final q =
                  int.tryParse(info['post_quantity']?.toString() ?? '0') ?? 0;
              reservedByPost[pid] = (reservedByPost[pid] ?? 0) + q;
            }
          }
        }
      }
    } catch (_) {}

    final List<String> overflowMessages = [];
    for (final entry in desiredByPost.entries) {
      final postId = entry.key;
      final desiredQty = entry.value;
      final restaurantId = postToRestaurant[postId];
      if (restaurantId == null) continue;

      final latestMap = latestByRestaurant[restaurantId] ??
          await _fetchRestaurantPostsQuantities(restaurantId);
      final latestPostQty = latestMap[postId] ?? 0;
      final reserved = reservedByPost[postId] ?? 0;
      final remaining = latestPostQty - reserved;

      if (remaining < desiredQty) {
        final name = postToName[postId] ?? 'รายการอาหาร';
        final left = remaining < 0 ? 0 : remaining;
        overflowMessages.add(
            '• "$name" เหลือ $left ชิ้น \n(คุณส่งคำขอไปเเล้ว $reserved / รอยืนยัน $reserved)');
      }
    }

    if (overflowMessages.isNotEmpty) {
      if (!mounted) return false;
      await showDialog(
        context: context,
        builder: (context) => AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Text('ไม่สามารถส่งคำขอเกินจำนวนคงเหลือ'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: overflowMessages
                .map((msg) => Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Text(msg),
                    ))
                .toList(),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('ตกลง'),
            ),
          ],
        ),
      );
      return false;
    }

    return true;
  }

  void _showPickUpTimeSheet(BuildContext context, Set<int> selectedItems,
      List<OrgCartItem> cartItems) {
    TimeOfDay selectedTime = TimeOfDay.now();

    // --- สร้างรายการชื่อร้านและเวลาเปิด-ปิด (แสดงทุกร้านที่เลือก) ---
    List<Widget> storeTimes = [];
    Set<String> shownStores = {};
    String openTimeStr = '';
    String closeTimeStr = '';
    for (final item
        in cartItems.where((item) => selectedItems.contains(item.id))) {
      if (shownStores.contains(item.store)) continue;
      String openStr = item.openTime;
      String closeStr = item.closeTime;
      // ตัดวินาทีออก ถ้ามี
      if (openStr.length >= 5) {
        final parts = openStr.split(':');
        if (parts.length >= 2) openStr = '${parts[0]}:${parts[1]}';
      }
      if (closeStr.length >= 5) {
        final parts = closeStr.split(':');
        if (parts.length >= 2) closeStr = '${parts[0]}:${parts[1]}';
      }
      storeTimes.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Row(
            children: [
              Text('• ',
                  style: TextStyle(
                      fontWeight: FontWeight.bold, color: Colors.orange)),
              Expanded(
                  child: Text(item.store,
                      style: TextStyle(fontWeight: FontWeight.bold))),
              Text('เปิด ',
                  style: TextStyle(
                      color: Colors.green[700], fontWeight: FontWeight.bold)),
              Text(openStr,
                  style: TextStyle(
                      color: Colors.green[700], fontWeight: FontWeight.bold)),
              Text(' ปิด ',
                  style: TextStyle(
                      color: Colors.red[700], fontWeight: FontWeight.bold)),
              Text(closeStr,
                  style: TextStyle(
                      color: Colors.red[700], fontWeight: FontWeight.bold)),
            ],
          ),
        ),
      );
      shownStores.add(item.store);
      // เก็บ open/close ของร้านแรกที่เลือกไว้ใช้ตรวจสอบ
      if (openTimeStr.isEmpty) openTimeStr = item.openTime;
      if (closeTimeStr.isEmpty) closeTimeStr = item.closeTime;
    }

    // --- ฟังก์ชันตรวจสอบเวลาเลือกใน basket.dart ---
    bool _validatePickupTimeWithOpenClose(
        TimeOfDay time, String openTimeStr, String closeTimeStr) {
      final openParts = openTimeStr.split(':');
      final closeParts = closeTimeStr.split(':');
      int openHour = openParts.length > 0 ? int.tryParse(openParts[0]) ?? 0 : 0;
      int openMinute =
          openParts.length > 1 ? int.tryParse(openParts[1]) ?? 0 : 0;
      int closeHour =
          closeParts.length > 0 ? int.tryParse(closeParts[0]) ?? 23 : 23;
      int closeMinute =
          closeParts.length > 1 ? int.tryParse(closeParts[1]) ?? 59 : 59;
      int pickedMinutes = time.hour * 60 + time.minute;
      int openMinutes = openHour * 60 + openMinute;
      int closeMinutes = closeHour * 60 + closeMinute;
      final now = TimeOfDay.fromDateTime(DateTime.now());
      int nowMinutes = now.hour * 60 + now.minute;
      if (pickedMinutes < nowMinutes) return false;
      if (pickedMinutes < openMinutes || pickedMinutes >= closeMinutes)
        return false;
      return true;
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) {
          return Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
            ),
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(context).viewInsets.bottom,
            ),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // --- เพิ่มแสดงชื่อร้านและเวลาเปิด-ปิดร้าน ---
                  ...storeTimes,
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      const Text(
                        'เลือกเวลาที่จะเข้ารับ',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Spacer(),
                      InkWell(
                        onTap: () async {
                          final picked = await showTimePicker(
                            context: context,
                            initialTime: selectedTime,
                          );
                          if (picked != null) {
                            bool isInvalid = false;
                            String warningMsg = '';
                            if (!_validatePickupTimeWithOpenClose(
                                picked, openTimeStr, closeTimeStr)) {
                              isInvalid = true;
                              warningMsg =
                                  'กรุณาเลือกเวลาระหว่างร้านเปิดถึงร้านปิด และไม่เป็นอดีต';
                            }
                            if (isInvalid) {
                              showDialog(
                                context: context,
                                builder: (context) => AlertDialog(
                                  shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(16)),
                                  backgroundColor: const Color(0xFFF8ECE7),
                                  content: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(Icons.warning_amber_rounded,
                                          color: Colors.red, size: 48),
                                      const SizedBox(height: 12),
                                      Text('เลือกเวลาไม่ถูกต้อง',
                                          style: TextStyle(
                                              fontSize: 20,
                                              fontWeight: FontWeight.bold,
                                              color: Colors.black),
                                          textAlign: TextAlign.center),
                                      const SizedBox(height: 8),
                                      Text(warningMsg,
                                          style: TextStyle(
                                              color: Colors.grey, fontSize: 14),
                                          textAlign: TextAlign.center),
                                      const SizedBox(height: 24),
                                      SizedBox(
                                        width: double.infinity,
                                        child: ElevatedButton(
                                          onPressed: () =>
                                              Navigator.of(context).pop(),
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor: Colors.green,
                                            foregroundColor: Colors.white,
                                            padding: const EdgeInsets.symmetric(
                                                vertical: 14),
                                            shape: RoundedRectangleBorder(
                                                borderRadius:
                                                    BorderRadius.circular(12)),
                                          ),
                                          child: const Text('ตกลง',
                                              style: TextStyle(
                                                  fontSize: 16,
                                                  fontWeight: FontWeight.bold)),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                              return;
                            }
                            setModalState(() => selectedTime = picked);
                          }
                        },
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              vertical: 8, horizontal: 24),
                          decoration: BoxDecoration(
                            color: Colors.orange[50],
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: Colors.orange.shade200),
                          ),
                          child: Text(
                            '${selectedTime.hour.toString().padLeft(2, '0')} : ${selectedTime.minute.toString().padLeft(2, '0')} น',
                            style: const TextStyle(
                              fontSize: 18,
                              color: Colors.deepOrange,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 1.2,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'ราคารวม',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        () {
                          double total = cartItems
                              .where((item) => selectedItems.contains(item.id))
                              .fold(
                                  0,
                                  (sum, item) =>
                                      sum + item.discountPrice * item.quantity);
                          return total == 0
                              ? 'ฟรี'
                              : '฿${total.toStringAsFixed(0)}';
                        }(),
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Color.fromARGB(255, 12, 173, 12),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: !_validatePickupTimeWithOpenClose(
                              selectedTime, openTimeStr, closeTimeStr)
                          ? null
                          : () async {
                              // --- เพิ่มการเช็คส่งคำขอเกินจำนวน ---
                              final ok = await _preflightValidateStock(
                                  selectedItems, cartItems);
                              if (!ok) return;
                              Navigator.pop(context);
                              await _submitBasketOrganizationOrder(
                                  selectedItems, cartItems, selectedTime);
                            },
                      label: const Text(
                        'ยืนยันคำขอ',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      icon: const Icon(Icons.check, color: Colors.white),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.green,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class OrgCartItem {
  final int id;
  final String name;
  final String store;
  final List<String> imgPaths;
  final double discountPrice;
  final int quantity;
  final int availableQuantity;
  final int postId;
  final int restaurantId;
  final String closeTime;
  final String openTime;
  final String expirationDate;

  OrgCartItem({
    required this.id,
    required this.name,
    required this.store,
    required this.imgPaths,
    required this.discountPrice,
    required this.quantity,
    required this.availableQuantity,
    required this.postId,
    required this.restaurantId,
    required this.closeTime,
    required this.openTime,
    required this.expirationDate,
  });

  factory OrgCartItem.fromJson(Map<String, dynamic> json) {
    final post = json['post'] ?? {};
    final restaurant = json['restaurant'] ?? {};
    final imgList = post['img_path'] as List<dynamic>?;

    List<String> imgPaths = [];
    if (imgList != null && imgList.isNotEmpty) {
      imgPaths = imgList
          .map((img) => img['img_path']?.toString() ?? '')
          .where((p) => p.isNotEmpty)
          .toList();
    }

    int parseInt(dynamic v) {
      if (v == null) return 0;
      if (v is int) return v;
      if (v is double) return v.toInt();
      if (v is String) return int.tryParse(v) ?? 0;
      return 0;
    }

    String closeTimeStr = restaurant['close_time']?.toString() ?? '';
    String openTimeStr = restaurant['open_time']?.toString() ?? '';
    String expirationDateStr = post['expiration_date']?.toString() ?? '';

    return OrgCartItem(
      id: parseInt(json['basket_org_id']),
      name: (post['post_name'] ?? '').toString(),
      store: (restaurant['restaurants_name'] ?? '').toString(),
      imgPaths: imgPaths,
      discountPrice:
          double.tryParse(post['price_special']?.toString() ?? '0') ?? 0,
      quantity: parseInt(json['food_quantity']),
      availableQuantity: parseInt(post['post_quantity']),
      postId: parseInt(post['post_id']),
      restaurantId: parseInt(restaurant['restaurants_id']),
      closeTime: closeTimeStr,
      openTime: openTimeStr,
      expirationDate: expirationDateStr,
    );
  }

  OrgCartItem copyWith({
    int? quantity,
  }) {
    return OrgCartItem(
      id: id,
      name: name,
      store: store,
      imgPaths: imgPaths,
      discountPrice: discountPrice,
      quantity: quantity ?? this.quantity,
      availableQuantity: availableQuantity,
      postId: postId,
      restaurantId: restaurantId,
      closeTime: closeTime,
      openTime: openTime,
      expirationDate: expirationDate,
    );
  }
}
