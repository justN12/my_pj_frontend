import 'dart:async';
import 'basket.dart';
import 'dart:convert';
import 'foods_detail.dart';
import '../config/api_config.dart';
import 'package:flutter/material.dart';
import '../user_button/user_noti.dart';
import 'package:http/http.dart' as http;
import '../user_button/user_navbar.dart';

class ExploreScreen extends StatefulWidget {
  final String userId;
  final String email;
  final String? initialCategory;

  const ExploreScreen({
    super.key,
    required this.userId,
    required this.email,
    this.initialCategory,
  });

  @override
  State<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends State<ExploreScreen>
    with TickerProviderStateMixin {
  List<Map<String, dynamic>> _foodPosts = [];
  bool _isLoading = true;
  String _errorMessage = '';
  final TextEditingController _searchController = TextEditingController();
  Map<String, dynamic>? _userData;
  bool _isLoadingUserData = true;
  String _selectedCategory = 'ทั้งหมด';
  AnimationController? _animationController;
  Animation<double>? _fadeAnimation;
  AnimationController? _cardAnimationController;
  Animation<Offset>? _slideAnimation;
  Timer? _realtimeTimer;
  final List<String> _categories = [
    'ทั้งหมด',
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

  final GlobalKey<State<UserNoti>> _userNotiKey = GlobalKey<State<UserNoti>>();

  @override
  void initState() {
    super.initState();
    if (widget.initialCategory != null) {
      _selectedCategory = widget.initialCategory!;
    }
    _initializeAnimations();
    _fetchFoodPosts();
    _fetchUserData();
    // อัพเดตอาหารหมดอายุแบบเรียลไทม์ทุก 1 นาที
    _realtimeTimer = Timer.periodic(Duration(minutes: 1), (timer) {
      if (mounted) setState(() {});
    });
    // เพิ่มการอัพเดตทุกวินาทีใน 1 นาทีสุดท้ายก่อนหมดอายุ
    _realtimeTimer = Timer.periodic(Duration(seconds: 1), (timer) {
      if (mounted) setState(() {});
    });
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

  @override
  void dispose() {
    _animationController?.dispose();
    _cardAnimationController?.dispose();
    _searchController.dispose();
    _realtimeTimer?.cancel();
    super.dispose();
  }

  Future<void> _fetchFoodPosts() async {
    try {
      setState(() {
        _isLoading = true;
        _errorMessage = '';
      });

      final response = await http.get(
        Uri.parse('${ApiConfig.baseUrl}${ApiConfig.getRestaurantPosts}'),
        headers: {'Content-Type': 'application/json'},
      );

      print('Response status: ${response.statusCode}');
      print('Response body: ${response.body}');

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
      print('Error fetching food posts: $e');
      setState(() {
        _errorMessage = 'เกิดข้อผิดพลาดในการเชื่อมต่อ';
        _isLoading = false;
      });
    }
  }

  Future<void> _fetchUserData() async {
    try {
      final response = await http.post(
        Uri.parse('${ApiConfig.baseUrl}${ApiConfig.getUser}'),
        headers: {'Content-Type': 'application/x-www-form-urlencoded'},
        body: {'user_id': widget.userId},
      );

      print('User data response status: ${response.statusCode}');
      print('User data response body: ${response.body}');

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);

        if (data is List && data.isNotEmpty) {
          setState(() {
            _userData = data[0];
            _isLoadingUserData = false;
          });
          print(
              'User data loaded: ${_userData?['user_name']} ${_userData?['user_surname']}');
        } else {
          print('No user data found');
          setState(() {
            _isLoadingUserData = false;
          });
        }
      } else {
        print('Failed to load user data: ${response.statusCode}');
        setState(() {
          _isLoadingUserData = false;
        });
      }
    } catch (e) {
      print('Error fetching user data: $e');
      setState(() {
        _isLoadingUserData = false;
      });
    }
  }

  void _refreshCartCount() {
    final state = _userNotiKey.currentState;
    if (state != null) {
      try {
        (state as dynamic).refreshCartCount();
      } catch (e) {
        print('Cannot refresh cart count: $e');
      }
    }
  }

  // เพิ่มฟังก์ชันสำหรับรีเฟรชข้อมูลโพสต์
  void _refreshPostsData() {
    _fetchFoodPosts();
  }

  List<Map<String, dynamic>> _getFilteredPosts() {
    List<Map<String, dynamic>> filteredPosts = _foodPosts;

    // กรองอาหารที่หมดอายุออก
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

    // กรองอาหารที่หมด (post_quantity == 0) ออก
    filteredPosts = filteredPosts
        .where((post) => (post['post_quantity'] ?? 0) != 0)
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

    if (_selectedCategory == 'ทั้งหมด') {
      // เฉพาะอาหารลดราคา ( price_special < price_normal และ price_special > 0 )
      filteredPosts = filteredPosts.where((post) {
        final priceNormal = (post['price_normal'] ?? 0);
        final priceSpecial = (post['price_special'] ?? 0);
        return priceSpecial > 0 && priceSpecial < priceNormal;
      }).toList();
    } else if (_selectedCategory == 'ราคาถูกที่สุด') {
      filteredPosts = filteredPosts
          .where((post) => (post['price_special'] ?? 0) > 0)
          .toList();
      filteredPosts.sort((a, b) {
        final priceA = (a['price_special'] ?? 0) as int;
        final priceB = (b['price_special'] ?? 0) as int;
        return priceA.compareTo(priceB);
      });
    } else if (_categoryToTypeId.containsKey(_selectedCategory)) {
      final targetTypeId = _categoryToTypeId[_selectedCategory];
      filteredPosts = filteredPosts.where((post) {
        final priceNormal = (post['price_normal'] ?? 0);
        final priceSpecial = (post['price_special'] ?? 0);
        return post['typefood_id'] == targetTypeId &&
            priceSpecial > 0 &&
            priceSpecial < priceNormal;
      }).toList();
    }

    return filteredPosts;
  }

  int get _cartCount {
    final state = _userNotiKey.currentState;
    if (state != null && state is UserNotiState) {
      return state.cartCount;
    }
    return 0;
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
              padding: const EdgeInsets.only(left: 24.0, top: 15.0),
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
                    child: const Icon(Icons.explore,
                        color: Colors.white, size: 22),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'สำรวจอาหาร',
                          style: TextStyle(
                            fontSize: 13,
                            color: Colors.white.withOpacity(0.9),
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.5,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'ค้นหาโปรดีที่ใกล้คุณ',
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
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: UserNoti(
                  key: _userNotiKey,
                  hasNotification: true,
                  userId: widget.userId,
                ),
              ),
            ],
          ),
        ),
      ),
      body: _fadeAnimation != null && _slideAnimation != null
          ? FadeTransition(
              opacity: _fadeAnimation!,
              child: SlideTransition(
                position: _slideAnimation!,
                child: Stack(
                  children: [
                    RefreshIndicator(
                      onRefresh: _fetchFoodPosts,
                      child: ListView(
                        physics: const BouncingScrollPhysics(),
                        padding: EdgeInsets.zero,
                        children: [
                          const SizedBox(height: 28),
                          _buildWelcomeSection(),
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
                                builder: (context) => BasketScreen(
                                  userId: widget.userId,
                                ),
                              ),
                            );
                            _refreshCartCount();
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
                              // Badge ซ้อนทับมุมขวาบน
                              Positioned(
                                top: -2,
                                right: -2,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 8, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: Colors.red,
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(
                                        color: Colors.white, width: 2),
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
              ),
            )
          : const Center(child: CircularProgressIndicator()),
      bottomNavigationBar: UserNavbar(
        userId: widget.userId,
        email: widget.email,
        currentIndex: 1,
      ),
    );
  }

  Widget _buildIconButton(IconData icon, String? badge, Color badgeColor) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 6),
      child: Stack(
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
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.1),
                  spreadRadius: 1,
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Icon(icon, color: Colors.white, size: 24),
          ),
          if (badge != null)
            Positioned(
              right: -2,
              top: -2,
              child: Container(
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [badgeColor, badgeColor.withOpacity(0.8)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.white, width: 2),
                  boxShadow: [
                    BoxShadow(
                      color: badgeColor.withOpacity(0.4),
                      spreadRadius: 1,
                      blurRadius: 4,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                constraints: const BoxConstraints(minWidth: 20, minHeight: 20),
                child: Text(
                  badge,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
            )
          else
            Positioned(
              right: 2,
              top: 2,
              child: Container(
                width: 12,
                height: 12,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [badgeColor, badgeColor.withOpacity(0.8)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: Colors.white, width: 2),
                  boxShadow: [
                    BoxShadow(
                      color: badgeColor.withOpacity(0.4),
                      spreadRadius: 1,
                      blurRadius: 3,
                      offset: const Offset(0, 1),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildWelcomeSection() {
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
                  _isLoadingUserData
                      ? 'สวัสดี! กำลังโหลด... '
                      : 'สวัสดี! ${_userData?['user_name'] ?? 'ผู้ใช้'} ',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: Colors.orange.shade700,
                    height: 1.2,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'มาสำรวจร้านอาหารและโปรโมชั่นใหม่ๆ กันเถอะ!',
                  style: TextStyle(
                    fontSize: 15,
                    color: Colors.grey[700],
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 16),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [Colors.orange.shade300, Colors.orange.shade400],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: Colors.orange.withOpacity(0.3),
                  spreadRadius: 2,
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: const Icon(
              Icons.explore,
              size: 32,
              color: Colors.white,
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
          hintText: 'ค้นหาอาหาร ร้านอาหาร หรือโปรโมชั่น...',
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
            '🍴 หมวดหมู่',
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
                ' ผลการค้นหา (${filteredPosts.length})',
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
            'กำลังค้นหาอาหารดีๆ...',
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
              Icons.search_off,
              size: 48,
              color: Colors.grey.shade400,
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'ไม่พบรายการอาหาร',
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
    final bool isFree = (post['price_special'] ?? 0) == 0;

    // Check if restaurant is closed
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
        // ยังสามารถคลิกดูรายละเอียดได้
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => FoodsDetail(
              foodPost: post,
              userId: widget.userId,
              email: widget.email,
            ),
            settings: RouteSettings(arguments: {
              'refreshPostsData': _refreshPostsData,
            }),
          ),
        );
        await _fetchFoodPosts();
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
        clipBehavior: Clip.hardEdge, // ป้องกัน overflow
        child: Row(
          children: [
            // Image section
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
                                Container(
                              color: Colors.grey.shade100,
                              child: Icon(Icons.restaurant_menu,
                                  color: Colors.grey.shade400, size: 32),
                            ),
                          )
                        : Container(
                            color: Colors.grey.shade100,
                            child: Icon(Icons.restaurant_menu,
                                color: Colors.grey.shade400, size: 32),
                          ),
                  ),
                  // Overlay "ปิด" if restaurant is closed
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
                  // Badge for free item
                  if (isFree)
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
                            SizedBox(width: 2),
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
                // height: 120, // ลบออก
                constraints:
                    BoxConstraints(minHeight: 120), // เพิ่มความสูงขั้นต่ำ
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
                                  fontSize: 14,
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
                                  fontSize: 14,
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
                            if (isFree && post['price_normal'] != null)
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    '฿${post['price_normal']}.00',
                                    style: TextStyle(
                                      fontSize: 14,
                                      color: Colors.grey[400],
                                      decoration: TextDecoration.lineThrough,
                                      decorationColor: Colors.grey[400],
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'ฟรี',
                                    style: TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold,
                                      color: Color.fromARGB(255, 13, 146, 20),
                                    ),
                                  ),
                                ],
                              )
                            // กรณีราคาพิเศษ (ไม่ฟรี)
                            else ...[
                              if (post['price_normal'] != null && !isFree)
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
                                isFree
                                    ? 'ฟรี'
                                    : '฿${post['price_special'] ?? '0'}.00',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  color: const Color.fromARGB(255, 71, 192, 15),
                                  height: 1.2,
                                ),
                              ),
                            ],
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
                    SizedBox(height: 8), // ใช้ระยะห่างแทน Spacer
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4.0),
                      child: Text(
                        ' ${post['saved_waste'] ?? '0'} กก. ต่อ 1 รายการ',
                        style: TextStyle(
                          fontSize: 12,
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
            Icons.restaurant_menu,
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

  int _calculateDiscountPercentage(
      String originalPrice, String discountedPrice) {
    try {
      final original = double.parse(originalPrice);
      final discounted = double.parse(discountedPrice);
      if (original <= 0) return 0;
      return (((original - discounted) / original) * 100).round();
    } catch (e) {
      return 0;
    }
  }
}

mixin UserNotiStateMixin {
  void refreshCartCount();
}
