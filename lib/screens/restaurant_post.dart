import 'dart:async';
import 'dart:convert';
import 'home_restaurants.dart';
import 'chat_restaurants.dart';
import 'settings_restaurants.dart';
import '../config/api_config.dart';
import 'restaurant_post_foods.dart';
import 'restaurant_update_foods.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../user_button/restaurant_navbar.dart';

class RestaurantPostScreen extends StatefulWidget {
  final String restaurantId;
  final String email;

  const RestaurantPostScreen({
    Key? key,
    required this.restaurantId,
    required this.email,
  }) : super(key: key);

  @override
  State<RestaurantPostScreen> createState() => _RestaurantPostScreenState();
}

class _RestaurantPostScreenState extends State<RestaurantPostScreen> {
  Timer? _realtimeTimer;
  final TextEditingController _searchController = TextEditingController();
  List<Map<String, dynamic>> restaurantPosts = [];
  List<Map<String, dynamic>> filteredPosts = [];
  bool _isLoading = true;
  String _errorMessage = '';
  String _selectedCategory = 'ทั้งหมด';
  String _selectedFilter = 'ไม่มี';

  final List<String> _categories = [
    'ทั้งหมด',
    'อาหารฟรี',
    'อาหารกล่อง',
    'อาหารกระป๋อง',
    'เบเกอรี่',
    'เครื่องดื่ม'
  ];

  final List<String> _filterOptions = ['ไม่มี', 'หมดสต็อก', 'หมดอายุ'];

  final Map<String, int> _categoryToTypeId = {
    'อาหารกล่อง': 1,
    'อาหารกระป๋อง': 2,
    'เบเกอรี่': 3,
    'เครื่องดื่ม': 4,
  };

  @override
  void initState() {
    super.initState();
    _fetchRestaurantPosts();
    // อัพเดตอาหารหมดอายุแบบเรียลไทม์ทุก 1 นาที
    _realtimeTimer = Timer.periodic(Duration(minutes: 1), (timer) {
      setState(() {
        // อัพเดต filteredPosts และ trigger UI rebuild
        filteredPosts = _getFilteredPosts();
      });
    });
    // เพิ่มการอัพเดตทุกวินาทีใน 1 นาทีสุดท้ายก่อนหมดอายุ
    _realtimeTimer = Timer.periodic(Duration(seconds: 1), (timer) {
      setState(() {
        filteredPosts = _getFilteredPosts();
      });
    });
  }

  Future<void> _fetchRestaurantPosts() async {
    setState(() {
      _isLoading = true;
      _errorMessage = '';
    });
    try {
      final url =
          '${ApiConfig.baseUrl}${ApiConfig.getRestaurantPosts}?restaurant_id=${widget.restaurantId}';
      final response = await http.get(Uri.parse(url));
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['success'] == true && data['data'] is List) {
          restaurantPosts = List<Map<String, dynamic>>.from(data['data']);
          filteredPosts = _getFilteredPosts();
        } else {
          _errorMessage = 'ไม่พบข้อมูลอาหาร';
        }
      } else {
        _errorMessage = 'เกิดข้อผิดพลาดในการโหลดข้อมูล';
      }
    } catch (e) {
      _errorMessage = 'เกิดข้อผิดพลาด: $e';
    }
    setState(() {
      _isLoading = false;
    });
  }

  void _filterPosts(String query) {
    setState(() {
      filteredPosts = _getFilteredPosts();
    });
  }

  List<Map<String, dynamic>> _getFilteredPosts() {
    List<Map<String, dynamic>> posts = _getSortedPosts();

    if (_searchController.text.isNotEmpty) {
      final searchTerm = _searchController.text.toLowerCase();
      posts = posts.where((post) {
        final postName = post['post_name']?.toString().toLowerCase() ?? '';
        return postName.contains(searchTerm);
      }).toList();
    }

    if (_selectedCategory == 'ทั้งหมด') {
    } else if (_selectedCategory == 'อาหารฟรี') {
      posts = posts.where((post) => (post['price_special'] ?? 0) == 0).toList();
    } else if (_categoryToTypeId.containsKey(_selectedCategory)) {
      final targetTypeId = _categoryToTypeId[_selectedCategory];
      posts =
          posts.where((post) => post['typefood_id'] == targetTypeId).toList();
    }

    // หมดสต็อก filter
    if (_selectedFilter == 'หมดสต็อก') {
      posts = posts.where((post) => (post['post_quantity'] ?? 0) == 0).toList();
    } else {
      // ถ้าไม่ใช่ตัวกรองหมดสต็อก ไม่แสดงอาหารที่หมด
      posts = posts.where((post) => (post['post_quantity'] ?? 0) > 0).toList();
    }

    // หมดอายุ filter
    if (_selectedFilter == 'หมดอายุ') {
      posts = posts.where((post) {
        final expirationDateStr = post['expiration_date']?.toString();
        if (expirationDateStr == null || expirationDateStr.isEmpty)
          return false;
        try {
          final parts = expirationDateStr.split(' ');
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
            final expDate = DateTime(year, month, day, hour, minute, second);
            final now = DateTime.now();
            return !expDate.isAfter(now);
          }
        } catch (_) {}
        return false;
      }).toList();
    } else {
      // ถ้าไม่ได้เลือกตัวกรอง 'หมดอายุ' ให้ไม่แสดงอาหารหมดอายุ
      posts = posts.where((post) {
        final expirationDateStr = post['expiration_date']?.toString();
        if (expirationDateStr == null || expirationDateStr.isEmpty) return true;
        try {
          final parts = expirationDateStr.split(' ');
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
            final expDate = DateTime(year, month, day, hour, minute, second);
            final now = DateTime.now();
            return expDate.isAfter(now);
          }
        } catch (_) {}
        return true;
      }).toList();
    }

    return posts;
  }

  List<Map<String, dynamic>> _getSortedPosts() {
    List<Map<String, dynamic>> sorted =
        List<Map<String, dynamic>>.from(restaurantPosts);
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

  Future<void> _deletePost(Map<String, dynamic> post) async {
    final url = '${ApiConfig.baseUrl}${ApiConfig.restaurantUpdateFoods}';
    try {
      final response = await http.post(
        Uri.parse(url),
        body: {
          'action': 'delete',
          'post_id': post['post_id'].toString(),
          'restaurant_id': widget.restaurantId,
        },
      );
      final data = jsonDecode(response.body);
      if (response.statusCode == 200 && data['success'] == true) {
        setState(() {
          restaurantPosts.removeWhere((p) => p['post_id'] == post['post_id']);
          filteredPosts.removeWhere((p) => p['post_id'] == post['post_id']);
        });

        // แสดงข้อความที่มีข้อมูลเพิ่มเติม
        String message = 'ลบรายการอาหารสำเร็จ';
        if (data['deleted_from_basket'] != null &&
            data['deleted_from_basket'] > 0) {
          message += ' (ลบออกจากตะกร้า ${data['deleted_from_basket']} รายการ)';
        }

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(message),
            backgroundColor: Colors.green,
            duration: Duration(seconds: 3),
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(data['message'] ?? 'เกิดข้อผิดพลาด'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('เกิดข้อผิดพลาด: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  void _showDeleteConfirmation(Map<String, dynamic> post) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('ยืนยันการลบ'),
        content: Text('คุณต้องการลบ ${post['post_name']} ใช่หรือไม่?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('ยกเลิก'),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(context);
              await _deletePost(post);
            },
            child: const Text('ลบ', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sortedPosts = _getFilteredPosts();

    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        automaticallyImplyLeading: false,
        flexibleSpace: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color(0xFFFF6B35),
                Color(0xFFFF8E53),
                Color(0xFFFFB366),
              ],
            ),
          ),
        ),
        title: const Text(
          'รายการอาหารที่ลงขาย',
          style: TextStyle(
            color: Colors.white,
            fontSize: 24,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: Column(
        children: [
          Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0xFFFFB366),
                  Colors.transparent,
                ],
                stops: [0.0, 0.3],
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                children: [
                  // ช่องค้นหา
                  Container(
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
                      onChanged: _filterPosts,
                      decoration: InputDecoration(
                        hintText: 'ค้นหาจากชื่ออาหาร...',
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
                                icon:
                                    Icon(Icons.clear, color: Colors.grey[600]),
                                onPressed: () {
                                  _searchController.clear();
                                  _filterPosts('');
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
                ],
              ),
            ),
          ),
          // หมวดหมู่
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 24, vertical: 0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      '🍴 หมวดหมู่',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                        letterSpacing: -0.5,
                      ),
                    ),
                    ElevatedButton.icon(
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => RestaurantPostFoodsScreen(
                              restaurantId: widget.restaurantId,
                              email: widget.email,
                            ),
                          ),
                        );
                      },
                      icon: const Icon(
                        Icons.add,
                        color: Colors.white,
                        size: 16,
                      ),
                      label: const Text(
                        'เพิ่มรายการใหม่',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFFF6B35),
                        elevation: 4,
                        shadowColor: const Color(0xFFFF6B35).withOpacity(0.3),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20),
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                      ),
                    ),
                  ],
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
                              color:
                                  isSelected ? Colors.white : Colors.grey[700],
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
          // จำนวนอาหารทั้งหมด
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'อาหารทั้งหมด (${sortedPosts.length})',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87,
                  ),
                ),
                PopupMenuButton<String>(
                  initialValue: _selectedFilter,
                  onSelected: (String value) {
                    setState(() {
                      _selectedFilter = value;
                    });
                  },
                  itemBuilder: (BuildContext context) {
                    return _filterOptions.map((String option) {
                      return PopupMenuItem<String>(
                        value: option,
                        child: Row(
                          children: [
                            Icon(
                              option == 'หมดสต็อก'
                                  ? Icons.inventory_2_outlined
                                  : option == 'หมดอายุ'
                                      ? Icons.schedule_outlined
                                      : Icons.filter_alt_off_outlined,
                              size: 20,
                              color: option == _selectedFilter
                                  ? Colors.orange.shade600
                                  : Colors.grey[600],
                            ),
                            const SizedBox(width: 8),
                            Text(
                              option,
                              style: TextStyle(
                                color: option == _selectedFilter
                                    ? Colors.orange.shade600
                                    : Colors.grey[800],
                                fontWeight: option == _selectedFilter
                                    ? FontWeight.bold
                                    : FontWeight.normal,
                              ),
                            ),
                          ],
                        ),
                      );
                    }).toList();
                  },
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: _selectedFilter != 'ไม่มี'
                          ? Colors.orange.shade50
                          : Colors.grey.shade50,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: _selectedFilter != 'ไม่มี'
                            ? Colors.orange.shade200
                            : Colors.grey.shade200,
                        width: 1,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.filter_list,
                          size: 20,
                          color: _selectedFilter != 'ไม่มี'
                              ? Colors.orange.shade600
                              : Colors.grey[600],
                        ),
                        const SizedBox(width: 6),
                        Text(
                          _selectedFilter == 'ไม่มี'
                              ? 'ตัวกรอง'
                              : _selectedFilter,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: _selectedFilter != 'ไม่มี'
                                ? Colors.orange.shade600
                                : Colors.grey[700],
                          ),
                        ),
                        const SizedBox(width: 4),
                        Icon(
                          Icons.keyboard_arrow_down,
                          size: 18,
                          color: _selectedFilter != 'ไม่มี'
                              ? Colors.orange.shade600
                              : Colors.grey[600],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: _isLoading
                ? const Center(
                    child: CircularProgressIndicator(
                      valueColor: AlwaysStoppedAnimation<Color>(
                        Color(0xFFFF6B35),
                      ),
                    ),
                  )
                : _errorMessage.isNotEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.error_outline,
                              size: 64,
                              color: Colors.grey[400],
                            ),
                            const SizedBox(height: 16),
                            Text(
                              _errorMessage,
                              style: TextStyle(
                                color: Colors.grey[600],
                                fontSize: 16,
                              ),
                            ),
                          ],
                        ),
                      )
                    : sortedPosts.isEmpty
                        ? Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.restaurant_menu,
                                  size: 64,
                                  color: Colors.grey[400],
                                ),
                                const SizedBox(height: 16),
                                Text(
                                  'ยังไม่มีรายการอาหาร',
                                  style: TextStyle(
                                    color: Colors.grey[600],
                                    fontSize: 18,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  'เริ่มต้นโดยการเพิ่มรายการอาหารใหม่',
                                  style: TextStyle(
                                    color: Colors.grey[500],
                                    fontSize: 14,
                                  ),
                                ),
                              ],
                            ),
                          )
                        : ListView.builder(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            itemCount: sortedPosts.length,
                            itemBuilder: (context, index) {
                              final post = sortedPosts[index];
                              return _buildPostCard(post);
                            },
                          ),
          ),
        ],
      ),
      bottomNavigationBar: RestaurantNavbar(
        restaurantId: widget.restaurantId,
        email: widget.email,
        currentIndex: 1,
      ),
    );
  }

  Widget _buildPostCard(Map<String, dynamic> post) {
    // ตรวจสอบหมดอายุ (รองรับเวลา)
    bool isExpired = false;
    final expirationDateStr = post['expiration_date']?.toString();
    if (expirationDateStr != null && expirationDateStr.isNotEmpty) {
      try {
        // รองรับรูปแบบ "02/08/2025 22:00:00"
        final parts = expirationDateStr.split(' ');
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
          final expDate = DateTime(year, month, day, hour, minute, second);
          final now = DateTime.now();
          if (!expDate.isAfter(now)) {
            isExpired = true;
          }
        }
      } catch (_) {}
    }
    // รูปภาพแรก
    String imageUrl = '';
    if (post['img_path'] is List && post['img_path'].isNotEmpty) {
      imageUrl = '${ApiConfig.baseUrl}${post['img_path'][0]['img_path'] ?? ''}';
    }
    // เช็คหมดสต็อก
    final isOutOfStock = (post['post_quantity'] ?? 0) == 0;

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.08),
            spreadRadius: 3,
            blurRadius: 12,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Stack(
            children: [
              ClipRRect(
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(20)),
                child: imageUrl.isNotEmpty
                    ? Image.network(
                        imageUrl,
                        height: 200,
                        width: double.infinity,
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) => Container(
                          height: 200,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [
                                Colors.grey[200]!,
                                Colors.grey[300]!,
                              ],
                            ),
                          ),
                          child: const Center(
                            child: Icon(
                              Icons.fastfood,
                              size: 48,
                              color: Colors.grey,
                            ),
                          ),
                        ),
                      )
                    : Container(
                        height: 200,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              Colors.grey[200]!,
                              Colors.grey[300]!,
                            ],
                          ),
                        ),
                        child: const Center(
                          child: Icon(
                            Icons.fastfood,
                            size: 48,
                            color: Colors.grey,
                          ),
                        ),
                      ),
              ),
              Positioned(
                top: 12,
                right: 12,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: isExpired
                        ? Colors.red.withOpacity(0.95)
                        : isOutOfStock
                            ? Colors.red.withOpacity(0.9)
                            : Colors.green.withOpacity(0.9),
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: Text(
                    isExpired
                        ? 'อาหารหมดอายุ'
                        : isOutOfStock
                            ? 'อาหารหมด'
                            : 'คงเหลือ ${post['post_quantity']} ชิ้น',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ชื่ออาหารและราคา
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        post['post_name'] ?? '',
                        style: const TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF2D3748),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        if ((post['price_normal'] ?? 0) > 0 &&
                            (post['price_special'] ?? 0) < post['price_normal'])
                          Text(
                            '฿${post['price_normal']}',
                            style: TextStyle(
                              decoration: TextDecoration.lineThrough,
                              color: Colors.grey[400],
                              fontSize: 16,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        Text(
                          (post['price_special'] ?? 0) == 0
                              ? 'ฟรี'
                              : '฿${post['price_special']}',
                          style: TextStyle(
                            color: (post['price_special'] ?? 0) == 0
                                ? Colors.green
                                : const Color(0xFFFF6B35),
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                // ข้อมูลเพิ่มเติม
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.grey[50],
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: Colors.orange[100],
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              post['type_food_name'] ?? '',
                              style: TextStyle(
                                color: Colors.orange[700],
                                fontWeight: FontWeight.w600,
                                fontSize: 12,
                              ),
                            ),
                          ),
                          const Spacer(),
                          const SizedBox(width: 4),
                          Text(
                            '${post['saved_waste'] ?? 0} กก. ต่อ 1 รายการ',
                            style: TextStyle(
                              color: Colors.green[700],
                              fontWeight: FontWeight.w600,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                // วันโพสต์และวันหมดอายุ
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'วันที่โพส',
                            style: TextStyle(
                              color: Colors.grey[700],
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              Icon(Icons.access_time,
                                  size: 16, color: Colors.grey[600]),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  (() {
                                    final postDateStr =
                                        post['post_date']?.toString() ?? '-';
                                    if (postDateStr == '-' ||
                                        postDateStr.isEmpty) return '-';
                                    try {
                                      final parts = postDateStr.split(' ');
                                      final date = parts[0];
                                      final time =
                                          parts.length > 1 ? parts[1] : '';
                                      if (time.isNotEmpty) {
                                        final timeParts = time.split(':');
                                        if (timeParts.length >= 2) {
                                          return '$date ${timeParts[0]} : ${timeParts[1]}';
                                        }
                                      }
                                      return postDateStr;
                                    } catch (_) {
                                      return postDateStr;
                                    }
                                  })(),
                                  style: TextStyle(
                                    color: Colors.grey[600],
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'วันหมดอายุ',
                            style: TextStyle(
                              color: Colors.red[700],
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              Icon(Icons.schedule,
                                  size: 16, color: Colors.red[600]),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  (() {
                                    final expStr =
                                        post['expiration_date']?.toString() ??
                                            '-';
                                    if (expStr == '-' || expStr.isEmpty)
                                      return '-';
                                    try {
                                      final parts = expStr.split(' ');
                                      final date = parts[0];
                                      final time =
                                          parts.length > 1 ? parts[1] : '';
                                      if (time.isNotEmpty) {
                                        final timeParts = time.split(':');
                                        if (timeParts.length >= 2) {
                                          return '$date ${timeParts[0]} : ${timeParts[1]}';
                                        }
                                      }
                                      return expStr;
                                    } catch (_) {
                                      return expStr;
                                    }
                                  })(),
                                  style: TextStyle(
                                    color: Colors.red[700],
                                    fontWeight: FontWeight.w500,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                // ร้านและปุ่มแก้ไข/ลบ
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: Colors.blue[50],
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          'ร้าน: ${post['restaurant']?['restaurants_name'] ?? ''}',
                          style: TextStyle(
                            color: Colors.blue[700],
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ),
                    Row(
                      children: [
                        Container(
                          margin: const EdgeInsets.only(left: 8),
                          decoration: BoxDecoration(
                            color: Colors.blue[50],
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: IconButton(
                            icon: const Icon(Icons.edit_outlined,
                                color: Colors.blue, size: 20),
                            onPressed: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) =>
                                      RestaurantUpdateFoodsScreen(
                                    restaurantId: widget.restaurantId,
                                    email: widget.email,
                                    postData: post,
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                        Container(
                          margin: const EdgeInsets.only(left: 8),
                          decoration: BoxDecoration(
                            color: Colors.red[50],
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: IconButton(
                            icon: const Icon(Icons.delete_outline,
                                color: Colors.red, size: 20),
                            onPressed: () => _showDeleteConfirmation(post),
                          ),
                        ),
                      ],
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

  @override
  void dispose() {
    _searchController.dispose();
    _realtimeTimer?.cancel();
    super.dispose();
  }
}
