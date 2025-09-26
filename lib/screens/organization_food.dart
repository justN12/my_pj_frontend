import 'dart:convert';
import 'basket_organization.dart';
import '../config/api_config.dart';
import 'package:flutter/material.dart';
import 'organization_food_detail.dart';
import 'package:http/http.dart' as http;
import '../user_button/organizations_navbar.dart';

class OrganizationFoodScreen extends StatefulWidget {
  final String organizationId;
  final String email;
  const OrganizationFoodScreen(
      {Key? key, required this.organizationId, required this.email})
      : super(key: key);

  @override
  State<OrganizationFoodScreen> createState() => _OrganizationFoodScreenState();
}

class _OrganizationFoodScreenState extends State<OrganizationFoodScreen>
    with TickerProviderStateMixin {
  List<Map<String, dynamic>> _foodPosts = [];
  bool _isLoading = true;
  String _errorMessage = '';
  final TextEditingController _searchController = TextEditingController();
  String _selectedCategory = 'ทั้งหมด';
  AnimationController? _animationController;
  Animation<double>? _fadeAnimation;
  AnimationController? _cardAnimationController;
  Animation<Offset>? _slideAnimation;

  final List<String> _categories = [
    'ทั้งหมด',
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

  int _cartCount = 0;

  @override
  void initState() {
    super.initState();
    _initializeAnimations();
    _fetchFoodPosts();
    _fetchCartCount();
  }

  void _initializeAnimations() {
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );
    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _animationController!, curve: Curves.easeInOut),
    );
    _cardAnimationController = AnimationController(
      duration: const Duration(milliseconds: 1200),
      vsync: this,
    );
    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.3),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _cardAnimationController!,
      curve: Curves.elasticOut,
    ));
    _animationController?.forward();
    _cardAnimationController?.forward();
  }

  Future<void> _fetchFoodPosts() async {
    try {
      setState(() {
        _isLoading = true;
        _errorMessage = '';
      });
      final response = await http.get(
        Uri.parse(
            '${ApiConfig.baseUrl}${ApiConfig.getRestaurantPosts}?organization_id=${widget.organizationId}'),
        headers: {'Content-Type': 'application/json'},
      );
      if (response.statusCode == 200) {
        final responseData = jsonDecode(response.body);
        if (responseData['success'] == true && responseData['data'] is List) {
          setState(() {
            _foodPosts = List<Map<String, dynamic>>.from(responseData['data']
                .where((post) => post['price_special'] == 0));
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

  List<Map<String, dynamic>> _getFilteredPosts() {
    List<Map<String, dynamic>> filteredPosts = _foodPosts;
    filteredPosts = filteredPosts.where((post) {
      // --- กรองตาม status_id และ block_user_id ---
      final restaurant = post['restaurant'];
      final statusId = restaurant?['status_id'];
      final blockUserId = restaurant?['block_user_id'];
      if (statusId == 0 || statusId == 2 || statusId == 3) return false;
      if (blockUserId == 1) return false;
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
    filteredPosts = filteredPosts
        .where((post) => (post['post_quantity'] ?? 0) != 0)
        .toList();
    // เฉพาะอาหารฟรี
    filteredPosts = filteredPosts
        .where((post) => (post['price_special'] ?? 0) == 0)
        .toList();
    if (_searchController.text.isNotEmpty) {
      filteredPosts = filteredPosts.where((post) {
        final postName = post['post_name']?.toString().toLowerCase() ?? '';
        final restaurantName =
            post['restaurant']?['restaurants_name']?.toString().toLowerCase() ??
                '';
        final searchTerm = _searchController.text.toLowerCase();
        return postName.contains(searchTerm) ||
            restaurantName.contains(searchTerm);
      }).toList();
    }
    if (_selectedCategory != 'ทั้งหมด' &&
        _categoryToTypeId.containsKey(_selectedCategory)) {
      final targetTypeId = _categoryToTypeId[_selectedCategory];
      filteredPosts = filteredPosts.where((post) {
        return post['typefood_id'] == targetTypeId;
      }).toList();
    }
    return filteredPosts;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(90.0),
        child: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                Colors.orange.shade300,
                Colors.deepOrange.shade400,
                Colors.red.shade400,
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.orange.withOpacity(0.4),
                spreadRadius: 2,
                blurRadius: 20,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: AppBar(
            backgroundColor: Colors.transparent,
            elevation: 0,
            titleSpacing: 0,
            automaticallyImplyLeading: false,
            title: Padding(
              padding: const EdgeInsets.only(top: 15.0, left: 16.0),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.25),
                      borderRadius: BorderRadius.circular(15),
                      border: Border.all(
                        color: Colors.white.withOpacity(0.3),
                        width: 1,
                      ),
                    ),
                    child: const Icon(Icons.card_giftcard,
                        color: Colors.white, size: 22),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'อาหารฟรีองค์กร',
                          style: TextStyle(
                            fontSize: 13,
                            color: Colors.white.withOpacity(0.9),
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.5,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'ลดขยะอาหารไปด้วยกัน',
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                            shadows: [
                              Shadow(
                                offset: Offset(0, 1),
                                blurRadius: 3,
                                color: Color.fromARGB(50, 0, 0, 0),
                              ),
                            ],
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      body: Stack(
        children: [
          _fadeAnimation != null && _slideAnimation != null
              ? FadeTransition(
                  opacity: _fadeAnimation!,
                  child: SlideTransition(
                    position: _slideAnimation!,
                    child: RefreshIndicator(
                      onRefresh: () async {
                        await _fetchFoodPosts();
                        await _fetchCartCount();
                      },
                      child: SingleChildScrollView(
                        physics: const BouncingScrollPhysics(),
                        child: Column(
                          children: [
                            const SizedBox(height: 28),
                            _buildWelcomeCard(),
                            const SizedBox(height: 32),
                            _buildSearchSection(),
                            const SizedBox(height: 24),
                            _buildCategoriesSection(),
                            const SizedBox(height: 32),
                            _buildFoodGridSection(),
                            const SizedBox(height: 120),
                          ],
                        ),
                      ),
                    ),
                  ),
                )
              : const Center(child: CircularProgressIndicator()),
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
      bottomNavigationBar: OrganizationsNavbar(
        organizationsId: widget.organizationId,
        email: widget.email,
        currentIndex: 1,
      ),
    );
  }

  Widget _buildWelcomeCard() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 24),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            Colors.orange.shade50,
            Colors.red.shade50,
            Colors.pink.shade50,
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(25),
        border: Border.all(
          color: Colors.orange.withOpacity(0.1),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.orange.withOpacity(0.15),
            spreadRadius: 3,
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'สวัสดี! ครับ',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: Colors.orange.shade700,
                    height: 1.2,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'ดูรายการอาหารฟรีที่องค์กรของคุณต้องการขอรับบริจาค!',
                  style: TextStyle(
                    fontSize: 15,
                    color: Colors.grey[700],
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchSection() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 24),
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
          hintText: 'ค้นหาอาหารฟรี ร้านอาหาร หรือประเภทอาหาร...',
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
    );
  }

  Widget _buildCategoriesSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24.0),
          child: Text(
            ' หมวดหมู่อาหารฟรี',
            style: const TextStyle(
              fontSize: 24,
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
                        color: isSelected ? Colors.white : Colors.grey[700],
                        fontWeight:
                            isSelected ? FontWeight.bold : FontWeight.w500,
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
                    padding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildFoodGridSection() {
    if (_isLoading) {
      return _buildLoadingSection();
    }
    if (_errorMessage.isNotEmpty) {
      return _buildErrorSection();
    }
    final filteredPosts = _getFilteredPosts();
    if (filteredPosts.isEmpty) {
      return _buildEmptySection();
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 12.0),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                ' อาหารฟรี (${filteredPosts.length})',
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: Colors.black87,
                  letterSpacing: -0.5,
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Colors.orange.shade50, Colors.orange.shade100],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(25),
                  border: Border.all(
                    color: Colors.orange.shade200,
                    width: 1,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.orange.withOpacity(0.1),
                      spreadRadius: 1,
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.eco, size: 16, color: Colors.orange.shade700),
                    const SizedBox(width: 4),
                    Text(
                      'ช่วยลดขยะ',
                      style: TextStyle(
                        color: Colors.orange.shade700,
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        ...filteredPosts.map((post) => _buildFoodItemCard(post)),
      ],
    );
  }

  Widget _buildLoadingSection() {
    return Container(
      height: 240,
      margin: const EdgeInsets.symmetric(horizontal: 24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.orange.withOpacity(0.08),
            spreadRadius: 0,
            blurRadius: 24,
            offset: const Offset(0, 12),
          ),
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            spreadRadius: 0,
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [Colors.orange.shade200, Colors.orange.shade300],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(50),
            ),
            child: CircularProgressIndicator(
              valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
              strokeWidth: 3,
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'กำลังค้นหาอาหารฟรี...',
            style: TextStyle(
              color: Colors.grey[700],
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'รอสักครู่นะคะ',
            style: TextStyle(
              color: Colors.grey[500],
              fontSize: 14,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorSection() {
    return Container(
      height: 240,
      margin: const EdgeInsets.symmetric(horizontal: 24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.orange.withOpacity(0.08),
            spreadRadius: 0,
            blurRadius: 24,
            offset: const Offset(0, 12),
          ),
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            spreadRadius: 0,
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.red.shade50,
              borderRadius: BorderRadius.circular(50),
            ),
            child: Icon(
              Icons.error_outline,
              size: 48,
              color: Colors.red.shade400,
            ),
          ),
          const SizedBox(height: 20),
          Text(
            _errorMessage,
            style: TextStyle(
              color: Colors.grey[700],
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: _fetchFoodPosts,
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.orange.shade400,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              elevation: 4,
            ),
            child: const Text('ลองใหม่'),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptySection() {
    return Container(
      height: 240,
      margin: const EdgeInsets.symmetric(horizontal: 24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.08),
            spreadRadius: 0,
            blurRadius: 24,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.grey.shade50,
              borderRadius: BorderRadius.circular(50),
            ),
            child: Icon(
              Icons.card_giftcard_outlined,
              size: 48,
              color: Colors.grey.shade400,
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'ไม่พบอาหารฟรี',
            style: TextStyle(
              color: Colors.grey[700],
              fontSize: 18,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'ลองเปลี่ยนคำค้นหาหรือหมวดหมู่',
            style: TextStyle(
              color: Colors.grey[500],
              fontSize: 14,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFoodItemCard(Map<String, dynamic> post) {
    String imageUrl = '';
    if (post['img_path'] != null &&
        post['img_path'] is List &&
        (post['img_path'] as List).isNotEmpty &&
        (post['img_path'][0]['img_path'] != null)) {
      imageUrl = '${ApiConfig.baseUrl}${post['img_path'][0]['img_path']}';
    }
    final Map<String, dynamic>? restaurant = post['restaurant'];
    bool isClosed = false;
    String closeTimeStr = restaurant?['close_time']?.toString() ?? '';
    if (closeTimeStr.isNotEmpty) {
      final now = DateTime.now();
      final parts = closeTimeStr.split(':');
      if (parts.length >= 2) {
        final closeHour = int.tryParse(parts[0]) ?? 23;
        final closeMinute = int.tryParse(parts[1]) ?? 59;
        final closeDate =
            DateTime(now.year, now.month, now.day, closeHour, closeMinute);
        if (now.isAfter(closeDate)) isClosed = true;
      }
    }
    return GestureDetector(
      onTap: () async {
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => OrganizationFoodDetailScreen(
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
        // **ไม่ต้องอัพเดต post['post_quantity'] ใน _foodPosts**
      },
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 8.0),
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
        child: Row(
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
                    borderRadius: BorderRadius.circular(16),
                    child: imageUrl.isNotEmpty
                        ? Image.network(
                            imageUrl,
                            fit: BoxFit.cover,
                            width: double.infinity,
                            height: double.infinity,
                            errorBuilder: (context, error, stackTrace) =>
                                _buildCompactImagePlaceholder(),
                          )
                        : _buildCompactImagePlaceholder(),
                  ),
                  if (isClosed)
                    Positioned.fill(
                      child: Container(
                        decoration: BoxDecoration(
                          color: Colors.black.withOpacity(0.45),
                          borderRadius: BorderRadius.circular(16),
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
                                  color: Colors.black.withOpacity(0.5),
                                  blurRadius: 8,
                                  offset: Offset(0, 2),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  Positioned(
                    top: 8,
                    left: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF10B981), Color(0xFF059669)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: [
                          BoxShadow(
                            color: Color(0xFF10B981).withOpacity(0.4),
                            spreadRadius: 0,
                            blurRadius: 8,
                            offset: Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: const [
                          Text(
                            'ฟรี',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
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
                constraints: const BoxConstraints(minHeight: 120),
                padding:
                    const EdgeInsets.only(right: 16.0, top: 12.0, bottom: 12.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                post['post_name'] ?? 'ไม่ระบุชื่อ',
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF2D3748),
                                  height: 1.2,
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'จากร้าน',
                                style: TextStyle(
                                  fontSize: 14,
                                  color: Colors.grey[500],
                                  height: 1.2,
                                ),
                              ),
                              Text(
                                restaurant?['restaurants_name'] ??
                                    'ไม่ระบุร้าน',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.orange.shade600,
                                  height: 1.2,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            if (post['price_normal'] != null)
                              Text(
                                '฿${post['price_normal']}.00',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.grey[400],
                                  decoration: TextDecoration.lineThrough,
                                  decorationColor: Colors.grey[400],
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            Text(
                              'ฟรี',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: const Color.fromARGB(255, 71, 192, 15),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: (post['post_quantity'] ?? 0) <= 0
                                    ? Colors.red.shade100
                                    : Colors.grey.shade100,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: (post['post_quantity'] ?? 0) <= 0
                                      ? Colors.red.shade200
                                      : Colors.grey.shade200,
                                  width: 1,
                                ),
                              ),
                              child: Text(
                                (post['post_quantity'] ?? 0) <= 0
                                    ? 'หมด'
                                    : 'คงเหลือ ${post['post_quantity'] ?? '0'}',
                                style: TextStyle(
                                  fontSize: 10,
                                  color: (post['post_quantity'] ?? 0) <= 0
                                      ? Colors.red[600]
                                      : Colors.grey[600],
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4.0),
                      child: Text(
                        '${post['saved_waste'] ?? '0'} กก. ต่อ 1 รายการ',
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
    );
  }

  Widget _buildCompactImagePlaceholder() {
    return Container(
      width: 120,
      height: 120,
      decoration: BoxDecoration(
        color: Colors.grey.shade100,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.card_giftcard,
            size: 32,
            color: Colors.grey.shade400,
          ),
          const SizedBox(height: 8),
          Text(
            'ไม่มีรูปภาพ',
            style: TextStyle(
              color: Colors.grey.shade500,
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}
