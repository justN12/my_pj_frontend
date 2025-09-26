import 'dart:convert';
import 'basket_organization.dart';
import '../config/api_config.dart';
import 'organization_food_detail.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

class RestaurantFoodsOrg extends StatefulWidget {
  final Map<String, dynamic> restaurant;
  final String organizationId;
  final String email;

  const RestaurantFoodsOrg({
    Key? key,
    required this.restaurant,
    required this.organizationId,
    required this.email,
  }) : super(key: key);

  @override
  State<RestaurantFoodsOrg> createState() => _RestaurantFoodsOrgState();
}

class _RestaurantFoodsOrgState extends State<RestaurantFoodsOrg> {
  List<Map<String, dynamic>> _foodPosts = [];
  bool _isLoading = true;
  String _errorMessage = '';
  final TextEditingController _searchController = TextEditingController();
  String _selectedCategory = 'ทั้งหมด';

  int _cartCount = 0;

  final List<String> _categories = [
    'ทั้งหมด',
    'อาหารฟรี',
    'ราคาถูกที่สุด',
    'อาหารกล่อง',
    'อาหารกระป๋อง',
    'เบเกอรี่',
    'เครื่องดื่ม'
  ];

  final Map<String, int> _categoryToTypeId = {
    'อาหารกล่อง': 1,
    'อาหารกระป๋อง': 2,
    'เบเกอรี่': 3,
    'เครื่องดื่ม': 4,
  };

  List<Map<String, dynamic>> _getFilteredPosts() {
    List<Map<String, dynamic>> posts = _getSortedPosts();
    posts = posts.where((post) => (post['post_quantity'] ?? 0) != 0).toList();
    // เฉพาะอาหารฟรี
    posts = posts.where((post) => (post['price_special'] ?? 0) == 0).toList();
    if (_searchController.text.isNotEmpty) {
      final searchTerm = _searchController.text.toLowerCase();
      posts = posts.where((post) {
        final postName = post['post_name']?.toString().toLowerCase() ?? '';
        final restaurantName =
            widget.restaurant['restaurants_name']?.toString().toLowerCase() ??
                '';
        return postName.contains(searchTerm) ||
            restaurantName.contains(searchTerm);
      }).toList();
    }
    if (_selectedCategory == 'ทั้งหมด') {
      return posts;
    } else if (_selectedCategory == 'อาหารฟรี') {
      return posts.where((post) => (post['price_special'] ?? 0) == 0).toList();
    } else if (_selectedCategory == 'ราคาถูกที่สุด') {
      posts = posts.where((post) => (post['price_special'] ?? 0) > 0).toList();
      posts.sort((a, b) {
        final priceA = (a['price_special'] ?? 0) as int;
        final priceB = (b['price_special'] ?? 0) as int;
        return priceA.compareTo(priceB);
      });
      return posts;
    } else if (_categoryToTypeId.containsKey(_selectedCategory)) {
      final targetTypeId = _categoryToTypeId[_selectedCategory];
      return posts
          .where((post) => post['typefood_id'] == targetTypeId)
          .toList();
    }
    return posts;
  }

  @override
  void initState() {
    super.initState();
    _fetchRestaurantFoods();
    _fetchCartCount();
  }

  Future<void> _fetchCartCount() async {
    try {
      final response = await http.get(
        Uri.parse(
            '${ApiConfig.baseUrl}basket_organization.php?organizations_id=${widget.organizationId}'),
        headers: ApiConfig.headers,
      );
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        int totalQty = 0;
        if (data is Map && data.containsKey('data') && data['data'] is List) {
          for (final item in data['data']) {
            final qty = item['food_quantity'];
            totalQty += qty is int ? qty : int.tryParse(qty.toString()) ?? 0;
          }
        }
        setState(() {
          _cartCount = totalQty;
        });
      }
    } catch (_) {}
  }

  Future<void> _fetchRestaurantFoods() async {
    setState(() {
      _isLoading = true;
      _errorMessage = '';
    });
    try {
      final response = await http.get(
        Uri.parse(
            '${ApiConfig.baseUrl}${ApiConfig.getRestaurantPosts}?restaurant_id=${widget.restaurant['restaurants_id']}'),
        headers: {'Content-Type': 'application/json'},
      );
      if (response.statusCode == 200) {
        final responseData = jsonDecode(response.body);
        if (responseData['success'] == true && responseData['data'] is List) {
          setState(() {
            _foodPosts = List<Map<String, dynamic>>.from(responseData['data']);
            _isLoading = false;
          });
        } else {
          setState(() {
            _errorMessage = 'ข้อมูลไม่ถูกต้อง';
            _isLoading = false;
          });
        }
      } else {
        setState(() {
          _errorMessage = 'ไม่สามารถโหลดข้อมูลได้';
          _isLoading = false;
        });
      }
    } catch (e) {
      setState(() {
        _errorMessage = 'เกิดข้อผิดพลาดในการเชื่อมต่อ';
        _isLoading = false;
      });
    }
  }

  List<Map<String, dynamic>> _getSortedPosts() {
    List<Map<String, dynamic>> sorted =
        List<Map<String, dynamic>>.from(_foodPosts);
    sorted.sort((a, b) {
      DateTime parseDate(String? s) {
        if (s == null) return DateTime(1970);
        try {
          final parts = s.split(' ');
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
            return DateTime(year, month, day, hour, minute, second);
          }
        } catch (_) {}
        return DateTime(1970);
      }

      return parseDate(b['post_date']?.toString())
          .compareTo(parseDate(a['post_date']?.toString()));
    });
    return sorted;
  }

  String _formatTime(String? timeStr) {
    if (timeStr == null || timeStr.isEmpty) return '-';
    final parts = timeStr.split(':');
    if (parts.length >= 2) {
      return '${parts[0].padLeft(2, '0')} : ${parts[1].padLeft(2, '0')}';
    }
    return timeStr;
  }

  @override
  Widget build(BuildContext context) {
    final restaurant = widget.restaurant;
    final sortedPosts = _getFilteredPosts();
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      appBar: AppBar(
        title: Text(
          restaurant['restaurants_name'] != null
              ? 'ร้าน ${restaurant['restaurants_name']}'
              : 'ร้านอาหาร',
        ),
        backgroundColor: Colors.orange.shade400,
      ),
      body: Stack(
        children: [
          SingleChildScrollView(
            child: Column(
              children: [
                // ส่วนโปรไฟล์ร้านอาหาร
                Container(
                  margin: const EdgeInsets.only(
                      left: 0, right: 0, top: 0, bottom: 0),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 0, vertical: 0),
                  child: Column(
                    children: [
                      Container(
                        margin: const EdgeInsets.only(
                            top: 0, left: 0, right: 0, bottom: 0),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 24, vertical: 24),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: const BorderRadius.only(
                            bottomLeft: Radius.circular(32),
                            bottomRight: Radius.circular(32),
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.orange.withOpacity(0.08),
                              spreadRadius: 0,
                              blurRadius: 24,
                              offset: const Offset(0, 8),
                            ),
                          ],
                        ),
                        child: Row(
                          children: [
                            GestureDetector(
                              onTap: () {
                                showDialog(
                                  context: context,
                                  builder: (context) => AlertDialog(
                                    title: Text('รายละเอียดร้านอาหาร'),
                                    content: Text(
                                      'ชื่อร้าน: ${restaurant['restaurants_name'] ?? '-'}\n'
                                      'เวลาเปิด: ${restaurant['open_time'] ?? '-'}\n'
                                      'เวลาปิด: ${restaurant['close_time'] ?? '-'}\n'
                                      'ที่อยู่: ${restaurant['address'] ?? '-'}\n'
                                      'เบอร์โทร: ${restaurant['phone'] ?? '-'}',
                                    ),
                                    actions: [
                                      TextButton(
                                        onPressed: () => Navigator.pop(context),
                                        child: const Text('ปิด'),
                                      ),
                                    ],
                                  ),
                                );
                              },
                              child: CircleAvatar(
                                radius: 38,
                                backgroundImage: restaurant['image_url'] != null
                                    ? NetworkImage(
                                        '${ApiConfig.baseUrl}${restaurant['image_url']}')
                                    : null,
                                backgroundColor: Colors.orange.shade50,
                                child: restaurant['image_url'] == null
                                    ? Icon(Icons.store,
                                        color: Colors.orange.shade400, size: 38)
                                    : null,
                              ),
                            ),
                            const SizedBox(width: 18),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    restaurant['restaurants_name'] != null
                                        ? 'ร้าน ${restaurant['restaurants_name']}'
                                        : '-',
                                    style: const TextStyle(
                                      fontSize: 22,
                                      fontWeight: FontWeight.bold,
                                      color: Color(0xFF2D3748),
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    'เวลาทำการ',
                                    style: TextStyle(
                                      fontSize: 14,
                                      color: Colors.grey[500],
                                    ),
                                  ),
                                  Text(
                                    '${_formatTime(restaurant['open_time']?.toString())} - ${_formatTime(restaurant['close_time']?.toString())}',
                                    style: TextStyle(
                                      fontSize: 16,
                                      color: const Color.fromARGB(
                                          255, 71, 192, 15),
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        margin: const EdgeInsets.only(top: 0),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 24, vertical: 10),
                        decoration: BoxDecoration(
                          color: Colors.grey.shade100,
                          borderRadius: const BorderRadius.only(
                            bottomLeft: Radius.circular(32),
                            bottomRight: Radius.circular(32),
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.info_outline,
                                color: Colors.orange.shade400, size: 20),
                            const SizedBox(width: 8),
                            Text(
                              'รายละเอียดร้านอาหาร',
                              style: TextStyle(
                                fontSize: 15,
                                color: Colors.grey[700],
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  margin:
                      const EdgeInsets.symmetric(horizontal: 24, vertical: 18),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.orange.withOpacity(0.08),
                        spreadRadius: 0,
                        blurRadius: 20,
                        offset: const Offset(0, 8),
                      ),
                      BoxShadow(
                        color: Colors.black.withOpacity(0.04),
                        spreadRadius: 0,
                        blurRadius: 8,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: TextField(
                    controller: _searchController,
                    onChanged: (value) => setState(() {}),
                    decoration: InputDecoration(
                      hintText: 'ค้นหาอาหาร ร้านอาหาร หรือประเภทอาหาร...',
                      hintStyle: TextStyle(
                        color: Colors.grey[400],
                        fontSize: 16,
                      ),
                      prefixIcon: Container(
                        padding: const EdgeInsets.all(12),
                        child: Icon(
                          Icons.search,
                          color: Colors.orange.shade600,
                          size: 26,
                        ),
                      ),
                      suffixIcon: _searchController.text.isNotEmpty
                          ? IconButton(
                              icon: Icon(Icons.clear, color: Colors.grey[600]),
                              onPressed: () {
                                _searchController.clear();
                                setState(() {});
                              },
                            )
                          : Container(
                              padding: const EdgeInsets.all(8),
                              child: Icon(
                                Icons.tune,
                                color: Colors.orange.shade600,
                                size: 24,
                              ),
                            ),
                      border: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 25,
                        vertical: 20,
                      ),
                    ),
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 24, vertical: 0),
                      child: Text(
                        '🍴 หมวดหมู่',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Colors.black87,
                          letterSpacing: -0.5,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      height: 50,
                      child: ListView.builder(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        itemCount: _categories.length,
                        itemBuilder: (context, index) {
                          final category = _categories[index];
                          final isSelected = _selectedCategory == category;

                          return Container(
                            margin: const EdgeInsets.only(left: 8, right: 8),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 300),
                              child: FilterChip(
                                label: Text(
                                  category,
                                  style: TextStyle(
                                    color: isSelected
                                        ? Colors.white
                                        : Colors.grey[700],
                                    fontWeight: isSelected
                                        ? FontWeight.bold
                                        : FontWeight.w500,
                                    fontSize: 14,
                                  ),
                                ),
                                selected: isSelected,
                                onSelected: (selected) {
                                  setState(() {
                                    _selectedCategory = category;
                                  });
                                },
                                backgroundColor: Colors.white,
                                selectedColor: Colors.orange.shade400,
                                checkmarkColor: Colors.white,
                                elevation: isSelected ? 8 : 2,
                                shadowColor: isSelected
                                    ? Colors.orange.withOpacity(0.3)
                                    : Colors.grey.withOpacity(0.2),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(25),
                                  side: BorderSide(
                                    color: isSelected
                                        ? Colors.orange.shade400
                                        : Colors.grey.shade200,
                                    width: 1,
                                  ),
                                ),
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 16, vertical: 8),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
                Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                  child: Row(
                    children: [
                      Text(
                        'อาหารทั้งหมด (${sortedPosts.length})',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Colors.black87,
                        ),
                      ),
                    ],
                  ),
                ),
                if (_isLoading)
                  const Padding(
                    padding: EdgeInsets.all(32),
                    child: CircularProgressIndicator(),
                  )
                else if (_errorMessage.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.all(32),
                    child: Text(_errorMessage,
                        style: TextStyle(color: Colors.red)),
                  )
                else if (sortedPosts.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(32),
                    child: Text('ไม่มีรายการอาหาร',
                        style: TextStyle(fontSize: 16)),
                  )
                else
                  ListView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: sortedPosts.length,
                    itemBuilder: (context, index) {
                      final post = sortedPosts[index];
                      String imageUrl = '';
                      if (post['img_path'] != null &&
                          post['img_path'] is List &&
                          (post['img_path'] as List).isNotEmpty &&
                          (post['img_path'][0]['img_path'] != null)) {
                        imageUrl =
                            '${ApiConfig.baseUrl}${post['img_path'][0]['img_path']}';
                      }
                      final bool isFree = (post['price_special'] ?? 0) == 0;
                      final restaurantName =
                          widget.restaurant['restaurants_name'] ?? '-';

                      bool isClosed = false;
                      String closeTimeStr =
                          widget.restaurant['close_time']?.toString() ?? '';
                      if (closeTimeStr.isNotEmpty) {
                        final now = DateTime.now();
                        final parts = closeTimeStr.split(':');
                        if (parts.length >= 2) {
                          final closeHour = int.tryParse(parts[0]) ?? 23;
                          final closeMinute = int.tryParse(parts[1]) ?? 59;
                          final closeDate = DateTime(now.year, now.month,
                              now.day, closeHour, closeMinute);
                          if (now.isAfter(closeDate)) isClosed = true;
                        }
                      }

                      return GestureDetector(
                          onTap: () async {
                            await Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) =>
                                    OrganizationFoodDetailScreen(
                                  foodPost: post,
                                  organizationId: widget.organizationId,
                                  email: widget.email,
                                  onCartChanged: () async {
                                    await _fetchCartCount();
                                    setState(() {});
                                  },
                                ),
                              ),
                            );
                            await _fetchCartCount();
                            setState(() {});
                          },
                          child: Container(
                            margin: const EdgeInsets.symmetric(
                                horizontal: 20.0, vertical: 8.0),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(20),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withOpacity(0.08),
                                  spreadRadius: 0,
                                  blurRadius: 16,
                                  offset: const Offset(0, 6),
                                ),
                              ],
                            ),
                            clipBehavior: Clip.hardEdge,
                            child: IntrinsicHeight(
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 120,
                                    height: 120,
                                    margin: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                    child: Stack(
                                      children: [
                                        ClipRRect(
                                          borderRadius:
                                              BorderRadius.circular(16),
                                          child: imageUrl.isNotEmpty
                                              ? Image.network(
                                                  imageUrl,
                                                  fit: BoxFit.cover,
                                                  width: double.infinity,
                                                  height: double.infinity,
                                                )
                                              : Container(
                                                  color: Colors.grey.shade100,
                                                  child: Icon(
                                                      Icons.restaurant_menu,
                                                      color:
                                                          Colors.grey.shade400,
                                                      size: 32),
                                                ),
                                        ),
                                        if (isClosed)
                                          Positioned.fill(
                                            child: Container(
                                              decoration: BoxDecoration(
                                                color: Colors.black
                                                    .withOpacity(0.45),
                                                borderRadius:
                                                    BorderRadius.circular(16),
                                              ),
                                              child: Center(
                                                child: Text(
                                                  'ปิด',
                                                  style: TextStyle(
                                                    color: Colors.red[600],
                                                    fontSize: 32,
                                                    fontWeight: FontWeight.bold,
                                                    shadows: [
                                                      Shadow(
                                                        color: Colors.black
                                                            .withOpacity(0.5),
                                                        blurRadius: 8,
                                                        offset: Offset(0, 2),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                        if (isFree)
                                          Positioned(
                                            top: 8,
                                            left: 8,
                                            child: Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      horizontal: 8,
                                                      vertical: 4),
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
                                                    BorderRadius.circular(12),
                                                boxShadow: [
                                                  BoxShadow(
                                                    color: Color(0xFF10B981)
                                                        .withOpacity(0.4),
                                                    spreadRadius: 0,
                                                    blurRadius: 8,
                                                    offset: Offset(0, 2),
                                                  ),
                                                ],
                                              ),
                                              child: Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: const [
                                                  SizedBox(width: 2),
                                                  Text(
                                                    'ฟรี',
                                                    style: TextStyle(
                                                      color: Colors.white,
                                                      fontWeight:
                                                          FontWeight.bold,
                                                      fontSize: 10,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                  Expanded(
                                    child: Container(
                                      alignment: Alignment.topCenter,
                                      padding: const EdgeInsets.only(
                                          right: 16.0, top: 12.0, bottom: 12.0),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    Text(
                                                      post['post_name'] ??
                                                          'ไม่ระบุชื่อ',
                                                      style: const TextStyle(
                                                        fontSize: 15,
                                                        fontWeight:
                                                            FontWeight.bold,
                                                        color:
                                                            Color(0xFF2D3748),
                                                        height: 1.2,
                                                      ),
                                                      maxLines: 2,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                    ),
                                                    SizedBox(height: 8),
                                                    Text(
                                                      'จากร้าน',
                                                      style: TextStyle(
                                                        fontSize: 14,
                                                        color: Colors.grey[500],
                                                        height: 1.2,
                                                      ),
                                                    ),
                                                    Text(
                                                      restaurantName,
                                                      style: TextStyle(
                                                        fontSize: 16,
                                                        fontWeight:
                                                            FontWeight.w600,
                                                        color: Colors
                                                            .orange.shade600,
                                                        height: 1.2,
                                                      ),
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              SizedBox(width: 8),
                                              Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.end,
                                                children: [
                                                  if (post['price_normal'] !=
                                                      null)
                                                    Text(
                                                      '฿${post['price_normal']}.00',
                                                      style: TextStyle(
                                                        fontSize: 12,
                                                        color: Colors.grey[400],
                                                        decoration:
                                                            TextDecoration
                                                                .lineThrough,
                                                        decorationColor:
                                                            Colors.grey[400],
                                                        fontWeight:
                                                            FontWeight.w500,
                                                      ),
                                                    ),
                                                  Text(
                                                    isFree
                                                        ? 'ฟรี'
                                                        : '฿${post['price_special'] ?? '0'}.00',
                                                    style: TextStyle(
                                                      fontSize: 18,
                                                      fontWeight:
                                                          FontWeight.bold,
                                                      color:
                                                          const Color.fromARGB(
                                                              255, 71, 192, 15),
                                                      height: 1.2,
                                                    ),
                                                  ),
                                                  SizedBox(height: 4),
                                                  Container(
                                                    padding: const EdgeInsets
                                                        .symmetric(
                                                        horizontal: 8,
                                                        vertical: 4),
                                                    decoration: BoxDecoration(
                                                      color:
                                                          Colors.grey.shade100,
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                              8),
                                                      border: Border.all(
                                                        color: Colors
                                                            .grey.shade200,
                                                        width: 1,
                                                      ),
                                                    ),
                                                    child: Text(
                                                      'คงเหลือ ${post['post_quantity'] ?? '0'}',
                                                      style: TextStyle(
                                                        fontSize: 10,
                                                        color: Colors.grey[600],
                                                        fontWeight:
                                                            FontWeight.w500,
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ],
                                          ),
                                          Spacer(),
                                          Padding(
                                            padding: const EdgeInsets.only(
                                                bottom: 4.0),
                                            child: Text(
                                              ' ${post['saved_waste'] ?? '0'} กก. ต่อ 1 รายการ',
                                              style: TextStyle(
                                                fontSize: 13,
                                                color: Colors.grey[600],
                                                height: 1.2,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ));
                    },
                  ),
                SizedBox(
                    height:
                        100), // เพิ่ม spacing ด้านล่างเพื่อให้ไม่ติดตะกร้าลอย
              ],
            ),
          ),
          // Floating cart button
          if (_cartCount > 0)
            Positioned(
              bottom: 32,
              right: 24,
              child: GestureDetector(
                onTap: () async {
                  await Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => BasketOrganizationScreen(
                        organizationId: widget.organizationId,
                        onCartChanged: () async {
                          await _fetchCartCount();
                          setState(() {});
                        },
                      ),
                    ),
                  );
                  await _fetchCartCount();
                  setState(() {});
                },
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      width: 64,
                      height: 64,
                      decoration: BoxDecoration(
                        color: Colors.green,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: Colors.green.withOpacity(0.25),
                            blurRadius: 12,
                            offset: Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Icon(Icons.shopping_cart_outlined,
                          color: Colors.white, size: 32),
                    ),
                    Positioned(
                      top: -2,
                      right: -2,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [Colors.orange, Colors.red],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: Colors.white, width: 2),
                        ),
                        child: Text(
                          _cartCount.toString(),
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }
}
