import 'dart:convert';
import '../config/api_config.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

class BasketScreen extends StatefulWidget {
  final String userId;
  final VoidCallback?
      onCartChanged; // เพิ่ม callback สำหรับแจ้งเตือนการเปลี่ยนแปลง

  const BasketScreen({super.key, required this.userId, this.onCartChanged});

  @override
  State<BasketScreen> createState() => _BasketScreenState();
}

class _BasketScreenState extends State<BasketScreen> {
  String selectedFilter = 'ทั้งหมด';
  final List<String> filterOptions = ['ทั้งหมด', 'ฟรี', 'ลดราคา'];
  Set<int> selectedItems = <int>{};
  List<CartItem>? _cachedCartItems; // เก็บข้อมูลไว้ cache
  Future<List<CartItem>>? _future; // เก็บ Future ไว้

  @override
  void initState() {
    super.initState();
    _future = fetchBasketItems(); // สร้าง Future เพียงครั้งเดียว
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

  Future<List<CartItem>> fetchBasketItems() async {
    // ส่ง user_id ไปกับ request เพื่อให้ backend ส่งเฉพาะของผู้ใช้ที่ login
    final response = await http.post(
      Uri.parse(ApiConfig.baseUrl + ApiConfig.basket),
      headers: ApiConfig.headers,
      body: json.encode({'user_id': widget.userId}),
    );
    if (response.statusCode == 200) {
      final decoded = json.decode(response.body);
      List<CartItem> cartItems;
      if (decoded is Map && decoded.containsKey('data')) {
        final List<dynamic> data = decoded['data'];
        cartItems = data.map((item) => CartItem.fromBasketJson(item)).toList();
      } else if (decoded is List) {
        cartItems =
            decoded.map((item) => CartItem.fromBasketJson(item)).toList();
      } else {
        throw Exception('รูปแบบข้อมูลไม่ถูกต้อง');
      }

      List<CartItem> validItems = [];
      for (final item in cartItems) {
        // เช็ควันหมดอายุ
        bool isExpired = false;
        try {
          final expStr = item.expirationDate;
          if (expStr.isNotEmpty) {
            DateTime? expDate;
            // รองรับรูปแบบ yyyy-MM-dd HH:mm:ss และ dd/MM/yyyy HH:mm:ss
            if (expStr.contains('-')) {
              // yyyy-MM-dd HH:mm:ss
              expDate = DateTime.tryParse(expStr);
            } else if (expStr.contains('/')) {
              // dd/MM/yyyy HH:mm:ss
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
      List<CartItem> cartItems) async {
    List<Future<void>> updateTasks = [];

    for (CartItem item in cartItems) {
      if (item.quantity > item.availableQuantity) {
        // ถ้าจำนวนในตะกร้าเกินจำนวนคงเหลือ ให้อัปเดต
        updateTasks.add(_updateBasketQuantity(item.id, item.availableQuantity));

        // อัปเดตข้อมูลใน object
        int index = cartItems.indexOf(item);
        if (index != -1) {
          cartItems[index] = CartItem(
            id: item.id,
            name: item.name,
            store: item.store,
            imageUrl: item.imageUrl,
            discountPrice: item.discountPrice,
            quantity: item.availableQuantity, // อัปเดตเป็นจำนวนที่คงเหลือ
            availableQuantity: item.availableQuantity,
            postId: item.postId,
            restaurantId: item.restaurantId,
            closeTime: item.closeTime, // <--- เพิ่มตรงนี้
            openTime: item.openTime, // <-- เพิ่มตรงนี้
            expirationDate: item.expirationDate, // <-- เพิ่มตรงนี้
          );
        }
      }
    }

    // รอให้การอัปเดตทั้งหมดเสร็จ
    if (updateTasks.isNotEmpty) {
      await Future.wait(updateTasks);

      // แจ้งเตือนผู้ใช้ว่ามีการปรับจำนวน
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

  // ใน _updateBasketQuantity ให้ return bool ว่าอัปเดตสำเร็จหรือไม่
  Future<bool> _updateBasketQuantity(int basketId, int newQuantity) async {
    final url = ApiConfig.baseUrl + ApiConfig.basketAdd;
    try {
      final response = await http.post(
        Uri.parse(url),
        headers: {
          'Content-Type': 'application/x-www-form-urlencoded',
        },
        body: {
          'basket_id': basketId.toString(),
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

  Future<void> deleteBasketItem(int basketId) async {
    final url = ApiConfig.baseUrl + ApiConfig.basketAdd;
    try {
      final response = await http.post(
        Uri.parse(url),
        headers: {
          'Content-Type': 'application/x-www-form-urlencoded',
        },
        body: {
          'basket_id': basketId.toString(),
          'action': 'delete',
        },
      );
      if (response.statusCode == 200) {
        setState(() {
          _cachedCartItems?.removeWhere((item) => item.id == basketId);
          selectedItems.remove(basketId);
        });
        // แจ้งเตือน parent ให้ refresh จำนวนตะกร้า
        if (widget.onCartChanged != null) widget.onCartChanged!();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('ลบรายการออกจากตะกร้าสำเร็จ'),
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

  Future<void> addBasketItem(/* params */) async {
    // หลังจากเพิ่มสำเร็จ
    if (widget.onCartChanged != null) widget.onCartChanged!();
  }

  List<CartItem> _applyFilter(List<CartItem> items) {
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
          'ตะกร้าของคุณ',
          style: TextStyle(
            color: Colors.black,
            fontSize: 18,
            fontWeight: FontWeight.w600,
          ),
        ),
        centerTitle: false,
      ),
      body: FutureBuilder<List<CartItem>>(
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

          // --- Group by ร้านค้า ---
          final Map<String, List<CartItem>> groupedByStore = {};
          for (final item in filteredItems) {
            groupedByStore.putIfAbsent(item.store, () => []).add(item);
          }

          return _buildGroupedCartContent(
              groupedByStore, totalPrice, totalItems);
        },
      ),
    );
  }

  Widget _buildGroupedCartContent(Map<String, List<CartItem>> groupedByStore,
      double totalPrice, int totalItems) {
    int totalAllItems = groupedByStore.values
        .expand((v) => v)
        .fold(0, (sum, item) => sum + item.quantity);

    return Column(
      children: [
        // Filter Section
        Container(
          color: Colors.white,
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.grey[100],
                  borderRadius: BorderRadius.circular(8),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: selectedFilter,
                    icon: const Icon(Icons.keyboard_arrow_down, size: 16),
                    style: const TextStyle(
                      fontSize: 14,
                      color: Colors.black87,
                    ),
                    isDense: true,
                    items: filterOptions.map((option) {
                      return DropdownMenuItem<String>(
                        value: option,
                        child: Text(option),
                      );
                    }).toList(),
                    onChanged: (value) {
                      if (value != null) {
                        setState(() {
                          selectedFilter = value;
                        });
                      }
                    },
                    dropdownColor: Colors.white,
                  ),
                ),
              ),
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
                        'ตะกร้าของคุณว่างเปล่า',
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
                    final anySelected =
                        items.any((item) => selectedItems.contains(item.id));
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
                          // --- ร้าน Header ---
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
                                          color: Colors
                                              .grey[600], // เปลี่ยนสีเป็นสีเทา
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
                          // --- รายการสินค้าในร้าน ---
                          ...items.map((item) => _buildCartItem(item)).toList(),
                        ],
                      ),
                    );
                  }).toList(),
                ),
        ),
        // Bottom Section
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
                        // ...existing code...
                        _showPickUpTimeSheet(context, selectedItems,
                            groupedByStore.values.expand((v) => v).toList());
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
                    'ยืนยันคำสั่ง (${selectedItems.length})',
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

  Widget _buildCartItem(CartItem item) {
    final isSelected = selectedItems.contains(item.id);
    final bool isQuantityAdjusted = item.quantity < item.availableQuantity;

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
          // Checkbox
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
              child: item.imageUrl.isNotEmpty
                  ? Image.network(
                      ApiConfig.baseUrl + item.imageUrl,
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
          // Product Info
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
                // แสดงจำนวนคงเหลือในสต็อก
                const SizedBox(height: 2),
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
                // แสดงการแจ้งเตือนหากจำนวนถูกปรับ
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
                    // Quantity Selector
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
                          // ปุ่มลดจำนวน (แสดง - เท่านั้น)
                          GestureDetector(
                            onTap: () async {
                              if (item.quantity > 1) {
                                final success = await _updateBasketQuantity(
                                    item.id, item.quantity - 1);
                                if (success) {
                                  setState(() {
                                    // อัพเดตจำนวนใน _cachedCartItems ทันที
                                    if (_cachedCartItems != null) {
                                      final idx = _cachedCartItems!
                                          .indexWhere((i) => i.id == item.id);
                                      if (idx != -1) {
                                        final updated = CartItem(
                                          id: item.id,
                                          name: item.name,
                                          store: item.store,
                                          imageUrl: item.imageUrl,
                                          discountPrice: item.discountPrice,
                                          quantity: item.quantity - 1,
                                          availableQuantity:
                                              item.availableQuantity,
                                          postId: item.postId,
                                          restaurantId: item.restaurantId,
                                          closeTime: item.closeTime,
                                          openTime: item.openTime,
                                          expirationDate: item.expirationDate,
                                        );
                                        _cachedCartItems![idx] = updated;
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
                                // แสดง dialog ยืนยันการลบ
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
                          // จำนวน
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
                          // ปุ่มเพิ่มจำนวน (แสดง + เท่านั้น)
                          GestureDetector(
                            onTap: item.quantity < item.availableQuantity
                                ? () async {
                                    final success = await _updateBasketQuantity(
                                        item.id, item.quantity + 1);
                                    if (success) {
                                      setState(() {
                                        // อัพเดตจำนวนใน _cachedCartItems ทันที
                                        if (_cachedCartItems != null) {
                                          final idx = _cachedCartItems!
                                              .indexWhere(
                                                  (i) => i.id == item.id);
                                          if (idx != -1) {
                                            final updated = CartItem(
                                              id: item.id,
                                              name: item.name,
                                              store: item.store,
                                              imageUrl: item.imageUrl,
                                              discountPrice: item.discountPrice,
                                              quantity: item.quantity + 1,
                                              availableQuantity:
                                                  item.availableQuantity,
                                              postId: item.postId,
                                              restaurantId: item.restaurantId,
                                              closeTime: item.closeTime,
                                              openTime: item.openTime,
                                              expirationDate:
                                                  item.expirationDate,
                                            );
                                            _cachedCartItems![idx] = updated;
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

  // เช็คเวลาร้านปิด (close_time) จาก CartItem
  bool _isRestaurantClosed(CartItem item) {
    if (item.closeTime.isEmpty) return false;
    try {
      final now = DateTime.now();
      final parts = item.closeTime.split(':');
      if (parts.length >= 2) {
        final closeHour = int.tryParse(parts[0]) ?? 23;
        final closeMinute = int.tryParse(parts[1]) ?? 59;
        final closeSecond = parts.length > 2 ? int.tryParse(parts[2]) ?? 0 : 0;
        final closeDate = DateTime(
          now.year,
          now.month,
          now.day,
          closeHour,
          closeMinute,
          closeSecond,
        );
        return now.isAfter(closeDate);
      }
    } catch (_) {}
    return false;
  }

  void _showPickUpTimeSheet(
      BuildContext context, Set<int> selectedItems, List<CartItem> cartItems) {
    TimeOfDay selectedTime = TimeOfDay.now();

    // เช็คว่ามีร้านที่ปิดหรือไม่ (เช็คเพียงครั้งเดียวต่อร้าน)
    bool anyClosed = false;
    String closedNames = '';
    Set<String> checkedStores = {}; // เก็บร้านที่เช็คแล้ว

    for (final item
        in cartItems.where((item) => selectedItems.contains(item.id))) {
      // ถ้าร้านนี้เช็คแล้วให้ข้าม
      if (checkedStores.contains(item.store)) continue;

      if (_isRestaurantClosed(item)) {
        anyClosed = true;
        closedNames += '${item.store}\n';
      }
      checkedStores.add(item.store); // เพิ่มร้านที่เช็คแล้ว
    }

    if (anyClosed) {
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: Row(
            mainAxisAlignment: MainAxisAlignment.center, // ย้ายไว้ตรงกลาง
            children: [
              Icon(Icons.warning, color: Colors.red.shade600, size: 28),
              const SizedBox(width: 8),
              const Text('เลือกเวลาก่อนร้านปิด'),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'ร้านอาหารปิดก่อนเวลาที่คุณเลือก:',
                style: TextStyle(fontWeight: FontWeight.w500),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.red[50],
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.red.shade200),
                ),
                child: Text(
                  closedNames.trim(),
                  style: TextStyle(
                    color: Colors.red.shade700,
                    fontSize: 14,
                  ),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('ตกลง'),
            ),
          ],
        ),
      );
      return;
    }

    // ฟังก์ชันตรวจสอบเวลาที่เลือกกับเวลาปิดร้าน
    bool _validatePickupTime(TimeOfDay time) {
      Set<String> checkedStores = {}; // เช็คเพียงครั้งเดียวต่อร้าน

      for (final item
          in cartItems.where((item) => selectedItems.contains(item.id))) {
        if (checkedStores.contains(item.store)) continue; // ข้ามร้านที่เช็คแล้ว

        if (item.closeTime.isNotEmpty) {
          try {
            final closeParts = item.closeTime.split(':');
            if (closeParts.length >= 2) {
              final closeHour = int.tryParse(closeParts[0]) ?? 23;
              final closeMinute = int.tryParse(closeParts[1]) ?? 59;
              final pickUpMinutes = time.hour * 60 + time.minute;
              final closeMinutes = closeHour * 60 + closeMinute;
              if (pickUpMinutes >= closeMinutes) {
                return false;
              }
            }
          } catch (_) {}
        }
        checkedStores.add(item.store);
      }
      return true;
    }

    // ฟังก์ชันตรวจสอบเวลาเลือกใน basket.dart
    bool _validatePickupTimeWithOpenClose(
        TimeOfDay time, String openTimeStr, String closeTimeStr) {
      final now = TimeOfDay.fromDateTime(DateTime.now());
      final pickedMinutes = time.hour * 60 + time.minute;
      final nowMinutes = now.hour * 60 + now.minute;
      if (pickedMinutes < nowMinutes) return false;
      final openParts = openTimeStr.split(':');
      final closeParts = closeTimeStr.split(':');
      if (openParts.length >= 2 && closeParts.length >= 2) {
        final openMinutes = (int.tryParse(openParts[0]) ?? 0) * 60 +
            (int.tryParse(openParts[1]) ?? 0);
        final closeMinutes = (int.tryParse(closeParts[0]) ?? 23) * 60 +
            (int.tryParse(closeParts[1]) ?? 59);
        if (pickedMinutes < openMinutes || pickedMinutes >= closeMinutes)
          return false;
      }
      return true;
    }

    showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (context) => StatefulBuilder(
              builder: (context, setModalState) {
                final isValidTime = _validatePickupTime(selectedTime);

                // สร้างรายการชื่อร้านและเวลาเปิดปิด
                List<Widget> storeTimes = [];
                Set<String> shownStores = {};
                for (final item in cartItems
                    .where((item) => selectedItems.contains(item.id))) {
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
                  storeTimes.add(Row(
                    children: [
                      Text('• ',
                          style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: Colors.orange)),
                      Expanded(
                          child: Text('${item.store}',
                              style: TextStyle(fontWeight: FontWeight.bold))),
                      Text(' เปิด ',
                          style: TextStyle(color: Colors.green[700])),
                      Text(openStr,
                          style: TextStyle(
                              color: Colors.green[700],
                              fontWeight: FontWeight.bold)),
                      Text(' ปิด ', style: TextStyle(color: Colors.red[700])),
                      Text(closeStr,
                          style: TextStyle(
                              color: Colors.red[700],
                              fontWeight: FontWeight.bold)),
                    ],
                  ));
                  shownStores.add(item.store);
                }

                return Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius:
                        BorderRadius.vertical(top: Radius.circular(20)),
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
                        // แสดงชื่อร้านและเวลาเปิด-ปิด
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
                                  // ดึง open/close จากร้านแรกที่เลือก
                                  String openTimeStr = '';
                                  String closeTimeStr = '';
                                  for (final item in cartItems.where((item) =>
                                      selectedItems.contains(item.id))) {
                                    openTimeStr = item.closeTime.replaceAll(
                                        RegExp(r'[0-9]{2}:[0-9]{2}:[0-9]{2}'),
                                        item.closeTime); // สมมติ open_time มีใน item
                                    closeTimeStr = item.closeTime;
                                    break;
                                  }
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
                                            borderRadius:
                                                BorderRadius.circular(16)),
                                        backgroundColor:
                                            const Color(0xFFF8ECE7),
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
                                                    color: Colors.grey,
                                                    fontSize: 14),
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
                                                  padding: const EdgeInsets
                                                      .symmetric(vertical: 14),
                                                  shape: RoundedRectangleBorder(
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                              12)),
                                                ),
                                                child: const Text('ตกลง',
                                                    style: TextStyle(
                                                        fontSize: 16,
                                                        fontWeight:
                                                            FontWeight.bold)),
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
                                  border:
                                      Border.all(color: Colors.orange.shade200),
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
                        if (!isValidTime) ...[
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.red[50],
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: Colors.red.shade300),
                            ),
                            child: Row(
                              children: [
                                Icon(Icons.warning,
                                    color: Colors.red.shade600, size: 20),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'เวลาที่เลือกหลังร้านปิด กรุณาเลือกเวลาใหม่',
                                    style: TextStyle(
                                      color: Colors.red.shade700,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                        const SizedBox(height: 24),
                        // ราคารวม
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
                                    .where((item) =>
                                        selectedItems.contains(item.id))
                                    .fold(
                                        0,
                                        (sum, item) =>
                                            sum +
                                            item.discountPrice * item.quantity);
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
                            onPressed: !isValidTime
                                ? null
                                : () async {
                                    if (!_validatePickupTime(selectedTime)) {
                                      // หาร้านที่ปิดก่อนเวลาที่เลือก (เช็คเพียงครั้งเดียวต่อร้าน)
                                      String affectedStores = '';
                                      Set<String> checkedStores = {};

                                      for (final item in cartItems.where(
                                          (item) => selectedItems
                                              .contains(item.id))) {
                                        if (checkedStores.contains(item.store))
                                          continue;

                                        if (item.closeTime.isNotEmpty) {
                                          final closeParts =
                                              item.closeTime.split(':');
                                          if (closeParts.length >= 2) {
                                            final closeHour =
                                                int.tryParse(closeParts[0]) ??
                                                    23;
                                            final closeMinute =
                                                int.tryParse(closeParts[1]) ??
                                                    59;
                                            final pickUpMinutes =
                                                selectedTime.hour * 60 +
                                                    selectedTime.minute;
                                            final closeMinutes =
                                                closeHour * 60 + closeMinute;
                                            if (pickUpMinutes >= closeMinutes) {
                                              affectedStores +=
                                                  '• ${item.store} (ปิด ${item.closeTime})\n';
                                            }
                                          }
                                        }
                                        checkedStores.add(item.store);
                                      }

                                      showDialog(
                                        context: context,
                                        builder: (context) => AlertDialog(
                                          shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(16),
                                          ),
                                          title: Column(
                                            children: [
                                              Icon(Icons.error,
                                                  color: Colors.red.shade600,
                                                  size: 32),
                                              const SizedBox(height: 8),
                                              const Text('ไม่สามารถยืนยันได้',
                                                  textAlign: TextAlign.center),
                                            ],
                                          ),
                                          content: Column(
                                            mainAxisSize: MainAxisSize.min,
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              const Text(
                                                'ร้านอาหารปิดก่อนเวลาที่คุณเลือก:',
                                                style: TextStyle(
                                                    fontWeight:
                                                        FontWeight.w500),
                                              ),
                                              const SizedBox(height: 12),
                                              Container(
                                                padding:
                                                    const EdgeInsets.all(12),
                                                decoration: BoxDecoration(
                                                  color: Colors.red[50],
                                                  borderRadius:
                                                      BorderRadius.circular(8),
                                                  border: Border.all(
                                                      color:
                                                          Colors.red.shade200),
                                                ),
                                                child: Text(
                                                  affectedStores.trim(),
                                                  style: TextStyle(
                                                    color: Colors.red.shade700,
                                                    fontSize: 14,
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(height: 12),
                                              const Text(
                                                'กรุณาเลือกเวลาใหม่ก่อนร้านปิด',
                                                style: TextStyle(
                                                  color: Colors.grey,
                                                  fontSize: 14,
                                                ),
                                              ),
                                            ],
                                          ),
                                          actions: [
                                            TextButton(
                                              onPressed: () =>
                                                  Navigator.of(context).pop(),
                                              child: const Text(
                                                'ตกลง',
                                                style: TextStyle(
                                                  fontWeight: FontWeight.bold,
                                                  fontSize: 16,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      );
                                      return;
                                    }
                                    Navigator.pop(context);
                                    await _submitBasketOrder(
                                        selectedItems, cartItems, selectedTime);
                                  },
                            label: Text(
                              'ยืนยันคำสั่งซื้อ',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color:
                                    !isValidTime ? Colors.grey : Colors.white,
                              ),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: !isValidTime
                                  ? Colors.grey[300]
                                  : Colors.green,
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
            ));
  }

  Future<void> _submitBasketOrder(Set<int> selectedItems,
      List<CartItem> cartItems, TimeOfDay pickUpTime) async {
    final url = ApiConfig.baseUrl + '/order_user.php';
    final userId = widget.userId;
    final pickUpTimeStr =
        '${pickUpTime.hour.toString().padLeft(2, '0')}:${pickUpTime.minute.toString().padLeft(2, '0')}:00';

    // --- ดึง oder_nb ล่าสุดจาก backend ---
    int oderNb = 1;
    try {
      final oderNbResp = await http.get(
        Uri.parse('${ApiConfig.baseUrl}/order_user.php'),
        headers: {'Content-Type': 'application/json'},
      );
      if (oderNbResp.statusCode == 200) {
        final oderNbJson = json.decode(oderNbResp.body);
        if (oderNbJson is Map &&
            oderNbJson['data'] is List &&
            oderNbJson['data'].isNotEmpty) {
          final orders = oderNbJson['data'] as List;
          final oderNbList = orders
              .map((o) => o['order_info']?['order_nb'])
              .where((nb) => nb != null)
              .map((nb) => int.tryParse(nb.toString()) ?? 0)
              .toList();
          if (oderNbList.isNotEmpty) {
            oderNb = (oderNbList.reduce((a, b) => a > b ? a : b)) + 1;
          }
        }
      }
    } catch (_) {}

    bool allSuccess = true;
    String message = '';
    for (final item
        in cartItems.where((item) => selectedItems.contains(item.id))) {
      final postId = item.postId.toString();
      final restaurantId = item.restaurantId.toString();

      try {
        final response = await http.post(
          Uri.parse(url),
          headers: {
            'Content-Type': 'application/json',
          },
          body: json.encode({
            'user_id': userId,
            'post_id': postId,
            'restaurant_id': restaurantId,
            'post_quantity': item.quantity.toString(),
            'pick_up_time': pickUpTimeStr,
            'order_nb': oderNb, // ส่งเลขคำสั่งซื้อ
          }),
        );
        // ลบข้อมูลในตะกร้าทันทีหลังสั่งซื้อสำเร็จ (เรียก basket.php)
        if (response.statusCode == 201 || response.statusCode == 200) {
          await _deleteBasketAfterOrderBasketPhp(userId, postId);
        } else {
          allSuccess = false;
          try {
            final jsonResp = json.decode(response.body);
            if (jsonResp is Map && jsonResp.containsKey('message')) {
              message = jsonResp['message'].toString();
            }
          } catch (_) {
            message = 'เกิดข้อผิดพลาดในการส่งคำสั่งซื้อ';
          }
        }
      } catch (e) {
        allSuccess = false;
        message = 'เกิดข้อผิดพลาดในการเชื่อมต่อ';
      }
    }

    setState(() {
      if (_cachedCartItems != null) {
        for (final item
            in cartItems.where((item) => selectedItems.contains(item.id))) {
          final idx = _cachedCartItems!.indexWhere((i) => i.id == item.id);
          if (idx != -1) {
            final updated = CartItem(
              id: item.id,
              name: item.name,
              store: item.store,
              imageUrl: item.imageUrl,
              discountPrice: item.discountPrice,
              quantity: 0,
              availableQuantity: item.availableQuantity - item.quantity,
              postId: item.postId,
              restaurantId: item.restaurantId,
              closeTime: item.closeTime,
              openTime: item.openTime,
              expirationDate: item.expirationDate,
            );
            _cachedCartItems![idx] = updated;
          }
        }
        _cachedCartItems!.removeWhere((item) => item.quantity == 0);
        selectedItems.clear();
      }
    });

    _showConfirmOrderDialog(context, pickUpTime, allSuccess, message);
  }

  // เพิ่มฟังก์ชันลบข้อมูลในตะกร้าหลังสั่งซื้อ (เรียก basket.php)
  Future<void> _deleteBasketAfterOrderBasketPhp(
      String userId, String postId) async {
    final url = ApiConfig.baseUrl + ApiConfig.basket;
    try {
      await http.post(
        Uri.parse(url),
        headers: {
          'Content-Type': 'application/x-www-form-urlencoded',
        },
        body: {
          'action': 'delete_by_user_post',
          'user_id': userId,
          'post_id': postId,
        },
      );
    } catch (e) {
      // ไม่ต้องแจ้ง error ผู้ใช้
    }
  }

  void _showConfirmOrderDialog(BuildContext context, TimeOfDay selectedTime,
      [bool success = true, String message = '']) {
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
              success ? 'ยืนยันคำสั่งซื้อ !' : 'เกิดข้อผิดพลาด',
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
                      : 'เกิดข้อผิดพลาดในการสั่งซื้อ'),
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
                onPressed: () {
                  Navigator.of(context).pop();
                  // TODO: อัพเดตจำนวนตะกร้า/refresh parent ถ้าต้องการ
                  if (widget.onCartChanged != null) widget.onCartChanged!();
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
}

class CartItem {
  final int id;
  final String name;
  final String store;
  final String imageUrl;
  final double discountPrice;
  final int quantity;
  final int availableQuantity;
  final int postId;
  final int restaurantId;
  final String closeTime;
  final String openTime;
  final String expirationDate;

  CartItem({
    required this.id,
    required this.name,
    required this.store,
    required this.imageUrl,
    required this.discountPrice,
    required this.quantity,
    required this.availableQuantity,
    required this.postId,
    required this.restaurantId,
    required this.closeTime,
    required this.openTime,
    required this.expirationDate,
  });

  factory CartItem.fromBasketJson(Map<String, dynamic> json) {
    final post = json['post'] ?? {};
    final restaurant = json['restaurant'] ?? {};
    final imgList = post['img_path'] as List<dynamic>?;

    String imageUrl = '';
    if (imgList != null && imgList.isNotEmpty) {
      imageUrl = imgList[0]['img_path']?.toString() ?? '';
    }

    int parseInt(dynamic v) {
      if (v == null) return 0;
      if (v is int) return v;
      if (v is double) return v.toInt();
      if (v is String) return int.tryParse(v) ?? 0;
      return 0;
    }

    // ดึง close_time และ expiration_date จาก restaurant
    String closeTimeStr = restaurant['close_time']?.toString() ?? '';
    String openTimeStr = restaurant['open_time']?.toString() ?? '';
    String expirationDateStr = post['expiration_date']?.toString() ?? '';

    return CartItem(
      id: parseInt(json['basket_id']),
      name: (post['post_name'] ?? '').toString(),
      store: (restaurant['restaurants_name'] ?? '').toString(),
      imageUrl: imageUrl,
      discountPrice:
          double.tryParse(post['price_special']?.toString() ?? '0') ?? 0,
      quantity: parseInt(json['food_quantity']),
      availableQuantity: parseInt(post['post_quantity']),
      postId: parseInt(post['post_id']),
      restaurantId:
          parseInt(restaurant['restaurant_id'] ?? restaurant['restaurants_id']),
      closeTime: closeTimeStr,
      openTime: openTimeStr,
      expirationDate: expirationDateStr,
    );
  }
}
