import 'dart:async';
import 'dart:convert';
import 'chat_screen.dart';
import 'foods_detail.dart';
import 'explore_screen.dart';
import 'user_statement.dart';
import 'settings_screen.dart';
import 'explore_free_screen.dart';
import '../config/api_config.dart';
import 'reataurant_foods_detail.dart';
import 'package:flutter/material.dart';
import '../user_button/user_noti.dart';
import 'package:http/http.dart' as http;
import '../user_button/user_navbar.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';

class HomeScreen extends StatefulWidget {
  final String userId;
  final String email;

  const HomeScreen({
    super.key,
    required this.userId,
    required this.email,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with TickerProviderStateMixin {
  Timer? _realtimeTimer;
  Map<String, dynamic>? _userData;
  List<dynamic>? _discountRestaurants;
  List<dynamic>? _freeFoodRestaurants;
  int _currentDiscountPage = 0;
  int _currentFreeFoodPage = 0;
  String _userLocation = 'กำลังโหลด...';
  Position? _currentPosition;
  bool _isLoadingRestaurants = true;
  bool _isLoadingUserData = true; // Add this line
  AnimationController? _animationController;
  Animation<double>? _fadeAnimation;
  AnimationController? _cardAnimationController;
  Animation<Offset>? _slideAnimation;
  double _totalSavedMoney = 0;
  double _totalSavedWaste = 0;
  bool _isLoadingSummary = true;

  @override
  void initState() {
    super.initState();
    print('HomeScreen initialized with userId: ${widget.userId}');
    print('HomeScreen initialized with email: ${widget.email}');
    _initializeAnimations();
    _getCurrentLocation();
    _fetchUserData();
    _fetchRestaurantPostsData();
    _fetchOrderSummary();
    // อัพเดตอาหารหมดอายุแบบเรียลไทม์ทุกวินาที (ลดการกระพริบ)
    _realtimeTimer = Timer.periodic(Duration(seconds: 1), (timer) {
      if (!mounted) return;
      bool hasExpired = false;
      final now = DateTime.now();
      if (_discountRestaurants != null) {
        for (final post in _discountRestaurants!) {
          final expirationDateStr = post['expiration_date']?.toString();
          if (expirationDateStr == null || expirationDateStr.isEmpty) continue;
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
              if (!expDate.isAfter(now)) {
                hasExpired = true;
                break;
              }
            }
          } catch (_) {}
        }
      }
      if (!hasExpired && _freeFoodRestaurants != null) {
        for (final post in _freeFoodRestaurants!) {
          final expirationDateStr = post['expiration_date']?.toString();
          if (expirationDateStr == null || expirationDateStr.isEmpty) continue;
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
              if (!expDate.isAfter(now)) {
                hasExpired = true;
                break;
              }
            }
          } catch (_) {}
        }
      }
      if (hasExpired) {
        _fetchRestaurantPostsData();
      }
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
    _realtimeTimer?.cancel();
    super.dispose();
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

        // getUser.php returns an array, so take the first element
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

  Future<void> _getCurrentLocation() async {
    bool serviceEnabled;
    LocationPermission permission;

    try {
      // Check if location services are enabled
      serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        setState(() => _userLocation = 'Location services are disabled');
        return;
      }

      // Check for location permission
      permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          setState(() => _userLocation = 'Location permissions are denied');
          return;
        }
      }

      if (permission == LocationPermission.deniedForever) {
        setState(() =>
            _userLocation = 'Location permissions are permanently denied');
        return;
      }

      // Get current position
      Position position = await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.high);

      // Get address from coordinates
      List<Placemark> placemarks = await placemarkFromCoordinates(
        position.latitude,
        position.longitude,
      );

      if (placemarks.isNotEmpty) {
        Placemark place = placemarks[0];
        setState(() {
          _userLocation =
              '${place.subLocality ?? ''} ${place.locality ?? ''} ${place.administrativeArea ?? ''}';
          if (_userLocation.trim().isEmpty) {
            _userLocation = '${position.latitude}, ${position.longitude}';
          }
        });
      }
    } catch (e) {
      print('Error getting location: $e');
      setState(() => _userLocation = 'Error getting location');
    }
  }

  // Updated method to fetch from restaurant_post_foods.php
  Future<void> _fetchRestaurantPostsData() async {
    try {
      setState(() {
        _isLoadingRestaurants = true;
      });

      final response = await http.get(
        Uri.parse('${ApiConfig.baseUrl}${ApiConfig.getRestaurantPosts}'),
        headers: {'Content-Type': 'application/json'},
      );

      print('Restaurant posts response status: ${response.statusCode}');
      print('Restaurant posts response body: ${response.body}');

      if (response.statusCode == 200) {
        final responseData = jsonDecode(response.body);
        if (responseData['success'] == true && responseData['data'] is List) {
          final List<dynamic> allPosts = responseData['data'];

          // กรองอาหารที่หมดอายุออก + กรองตาม status_id และ block_user_id
          List<dynamic> validPosts = allPosts.where((post) {
            final restaurant = post['restaurant'];
            final statusId = restaurant?['status_id'];
            final blockUserId = restaurant?['block_user_id'];
            if (statusId == 0 || statusId == 2 || statusId == 3) return false;
            if (blockUserId == 1) return false;
            final expirationDateStr = post['expiration_date']?.toString();
            if (expirationDateStr == null || expirationDateStr.isEmpty)
              return true;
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
                final expDate =
                    DateTime(year, month, day, hour, minute, second);
                final now = DateTime.now();
                return expDate.isAfter(now);
              }
            } catch (_) {}
            return true;
          }).toList();

          setState(() {
            // Separate free food (price_special = 0) from discounted food
            _freeFoodRestaurants = validPosts
                .where((post) =>
                    (post['price_special'] ?? 0) == 0 &&
                    (post['post_quantity'] ?? 0) != 0)
                .toList();
            _discountRestaurants = validPosts
                .where((post) =>
                    (post['price_special'] ?? 0) > 0 &&
                    (post['price_special'] ?? 0) <
                        (post['price_normal'] ?? 0) &&
                    (post['post_quantity'] ?? 0) != 0)
                .toList();
            // Sort discount restaurants by price_special (lowest price first)
            _discountRestaurants!.sort((a, b) {
              final priceA = (a['price_special'] ?? 0) as int;
              final priceB = (b['price_special'] ?? 0) as int;
              return priceA.compareTo(priceB);
            });
            _isLoadingRestaurants = false;
          });

          print('Free food items: ${_freeFoodRestaurants?.length}');
          print('Discount items: ${_discountRestaurants?.length}');
        } else {
          print('Invalid response format');
          setState(() {
            _isLoadingRestaurants = false;
          });
        }
      } else {
        print('Failed to load restaurant posts: ${response.statusCode}');
        setState(() {
          _isLoadingRestaurants = false;
        });
      }
    } catch (e) {
      print('Error fetching restaurant posts: $e');
      setState(() {
        _isLoadingRestaurants = false;
      });
    }
  }

  Future<void> _fetchOrderSummary() async {
    setState(() {
      _isLoadingSummary = true;
    });
    try {
      final url = Uri.parse(
          '${ApiConfig.baseUrl}${ApiConfig.orderUser}?user_id=${widget.userId}');
      final response = await http.get(url, headers: ApiConfig.headers);
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success'] == true && data['data'] is List) {
          final List<dynamic> orders = data['data'];
          double savedMoney = 0;
          double savedWaste = 0;
          for (final order in orders) {
            final orderInfo = order['order_info'] ?? {};
            final post = order['post'] ?? {};
            final status = orderInfo['status'];
            if (status == 3) {
              final priceNormal =
                  double.tryParse(post['price_normal']?.toString() ?? '0') ?? 0;
              final priceSpecial =
                  double.tryParse(post['price_special']?.toString() ?? '0') ??
                      0;
              final qty =
                  int.tryParse(orderInfo['post_quantity']?.toString() ?? '1') ??
                      1;
              final savedWasteVal =
                  double.tryParse(post['saved_waste']?.toString() ?? '0') ?? 0;
              savedMoney += (priceNormal - priceSpecial) * qty;
              savedWaste += savedWasteVal * qty;
            }
          }
          setState(() {
            _totalSavedMoney = savedMoney;
            _totalSavedWaste = savedWaste;
            _isLoadingSummary = false;
          });
        } else {
          setState(() {
            _totalSavedMoney = 0;
            _totalSavedWaste = 0;
            _isLoadingSummary = false;
          });
        }
      } else {
        setState(() {
          _totalSavedMoney = 0;
          _totalSavedWaste = 0;
          _isLoadingSummary = false;
        });
      }
    } catch (e) {
      setState(() {
        _totalSavedMoney = 0;
        _totalSavedWaste = 0;
        _isLoadingSummary = false;
      });
    }
  }

  // Helper to check if restaurant is closed
  bool _isRestaurantClosed(Map<String, dynamic> restaurant) {
    if (restaurant == null || restaurant['close_time'] == null) return false;
    try {
      final closeTimeStr = restaurant['close_time'].toString(); // "HH:mm:ss"
      final now = DateTime.now();
      final closeParts = closeTimeStr.split(':');
      if (closeParts.length >= 2) {
        final closeTime = DateTime(
          now.year,
          now.month,
          now.day,
          int.parse(closeParts[0]),
          int.parse(closeParts[1]),
          closeParts.length > 2 ? int.parse(closeParts[2]) : 0,
        );
        return now.isAfter(closeTime);
      }
    } catch (_) {}
    return false;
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
                    child: const Icon(Icons.location_on,
                        color: Colors.white, size: 22),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'สถานที่ปัจจุบัน',
                          style: TextStyle(
                            fontSize: 13,
                            color: Colors.white.withOpacity(0.9),
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.5,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _userLocation,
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
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 28),
                      _buildWelcomeCard(),
                      const SizedBox(height: 32),
                      Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 24.0, vertical: 12.0),
                        child: Row(
                          children: [
                            const Text(
                              'สรุปการลดขยะอาหาร',
                              style: TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.bold,
                                color: Colors.black87,
                                height: 1.2,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 6),
                      _buildFoodWasteSummary(),
                      const SizedBox(height: 32),
                      _buildSectionTitle(' ลดราคาพิเศษ', () {
                        Navigator.pushReplacement(
                          context,
                          MaterialPageRoute(
                            builder: (context) => ExploreScreen(
                              userId: widget.userId,
                              email: widget.email,
                              initialCategory: 'ราคาถูกที่สุด',
                            ),
                          ),
                        );
                      }),
                      _buildDiscountSection(),
                      const SizedBox(height: 32),
                      _buildSectionTitle(' อาหารฟรี', () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => ExploreFreeScreen(
                              userId: widget.userId,
                              email: widget.email,
                            ),
                          ),
                        );
                      }),
                      _buildFreeFoodSection(),
                      const SizedBox(height: 120),
                    ],
                  ),
                ),
              ),
            )
          : const Center(child: CircularProgressIndicator()),
      bottomNavigationBar: UserNavbar(
        userId: widget.userId,
        email: widget.email,
        currentIndex: 0,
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

  Widget _buildWelcomeCard() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 24),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            Colors.blue.shade50,
            Colors.indigo.shade50,
            Colors.purple.shade50,
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(25),
        border: Border.all(
          color: Colors.blue.withOpacity(0.1),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.blue.withOpacity(0.15),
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
                      ? 'สวัสดีค่ะ! กำลังโหลด... '
                      : 'สวัสดีค่ะ! ${_userData?['user_name'] ?? 'ผู้ใช้'} ',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: Colors.indigo.shade700,
                    height: 1.2,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'ค้นหาอาหารลดราคาและฟรีใกล้คุณ มาร่วมลดขยะอาหารไปด้วยกัน',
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
              Icons.restaurant_menu,
              size: 32,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionTitle(String title, VoidCallback onTap) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 12.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: Colors.black87,
              letterSpacing: -0.5,
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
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
            child: GestureDetector(
              onTap: onTap,
              child: Text(
                'ดูทั้งหมด',
                style: TextStyle(
                  color: Colors.orange.shade700,
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDiscountSection() {
    if (_isLoadingRestaurants) {
      return _buildLoadingSection();
    }

    if (_discountRestaurants == null || _discountRestaurants!.isEmpty) {
      return _buildEmptySection('ไม่มีอาหารลดราคา', Icons.local_offer);
    }

    return Column(
      children: [
        SizedBox(
          height: 350,
          child: PageView.builder(
            itemCount: _discountRestaurants!.length,
            onPageChanged: (index) {
              setState(() {
                _currentDiscountPage = index;
              });
            },
            itemBuilder: (context, index) {
              final post = _discountRestaurants![index];
              // Get first image from img_path array
              String imagePath = '';
              if (post['img_path'] != null &&
                  post['img_path'] is List &&
                  (post['img_path'] as List).isNotEmpty &&
                  (post['img_path'][0]['img_path'] != null)) {
                imagePath =
                    '${ApiConfig.baseUrl}${post['img_path'][0]['img_path']}';
              }
              return _buildDiscountCard(
                context,
                imagePath: imagePath,
                profileImagePath: post['restaurant']?['image_url'] != null
                    ? '${ApiConfig.baseUrl}${post['restaurant']['image_url']}'
                    : '',
                itemName: post['post_name'] ?? 'ไม่ระบุชื่อ',
                shopName:
                    post['restaurant']?['restaurants_name'] ?? 'ไม่ระบุร้าน',
                originalPrice: post['price_normal']?.toString() ?? '0',
                discountedPrice: post['price_special']?.toString() ?? '0',
                quantity: post['post_quantity']?.toString() ?? '0',
              );
            },
          ),
        ),
        _buildPaginationDots(
            _discountRestaurants!.length, _currentDiscountPage),
      ],
    );
  }

  Widget _buildFreeFoodSection() {
    if (_isLoadingRestaurants) {
      return _buildLoadingSection();
    }

    if (_freeFoodRestaurants == null || _freeFoodRestaurants!.isEmpty) {
      return _buildEmptySection('ไม่มีอาหารฟรี', Icons.free_breakfast);
    }

    return Column(
      children: [
        SizedBox(
          height: 350,
          child: PageView.builder(
            itemCount: _freeFoodRestaurants!.length,
            onPageChanged: (index) {
              setState(() {
                _currentFreeFoodPage = index;
              });
            },
            itemBuilder: (context, index) {
              final post = _freeFoodRestaurants![index];
              // Get first image from img_path array
              String imagePath = '';
              if (post['img_path'] != null &&
                  post['img_path'] is List &&
                  (post['img_path'] as List).isNotEmpty &&
                  (post['img_path'][0]['img_path'] != null)) {
                imagePath =
                    '${ApiConfig.baseUrl}${post['img_path'][0]['img_path']}';
              }
              return _buildFreeFoodCard(
                context,
                imagePath: imagePath,
                profileImagePath: post['restaurant']?['image_url'] != null
                    ? '${ApiConfig.baseUrl}${post['restaurant']['image_url']}'
                    : '',
                itemName: post['post_name'] ?? 'ไม่ระบุชื่อ',
                shopName:
                    post['restaurant']?['restaurants_name'] ?? 'ไม่ระบุร้าน',
                quantity: post['post_quantity']?.toString() ?? '0',
                originalPrice: post['price_normal']?.toString() ?? '0',
              );
            },
          ),
        ),
        _buildPaginationDots(
            _freeFoodRestaurants!.length, _currentFreeFoodPage),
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
            'กำลังโหลดข้อมูล...',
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

  Widget _buildEmptySection(String message, IconData icon) {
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
              icon,
              size: 48,
              color: Colors.grey.shade400,
            ),
          ),
          const SizedBox(height: 20),
          Text(
            message,
            style: TextStyle(
              color: Colors.grey[700],
              fontSize: 18,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'ลองมาดูใหม่ภายหลังนะคะ',
            style: TextStyle(
              color: Colors.grey[500],
              fontSize: 14,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDiscountCard(
    BuildContext context, {
    required String imagePath,
    required String profileImagePath,
    required String itemName,
    required String shopName,
    required String originalPrice,
    required String discountedPrice,
    required String quantity,
  }) {
    // Find the corresponding post data for navigation
    final post = _discountRestaurants!.firstWhere(
      (p) => p['post_name'] == itemName,
      orElse: () => {},
    );
    final isClosed =
        post['restaurant'] != null && _isRestaurantClosed(post['restaurant']);

    return GestureDetector(
      onTap: () {
        if (post.isNotEmpty) {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => FoodsDetail(
                foodPost: post,
                userId: widget.userId,
                email: widget.email,
              ),
            ),
          );
        }
      },
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 24.0),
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
            BoxShadow(
              color: Colors.black.withOpacity(0.04),
              spreadRadius: 0,
              blurRadius: 8,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                // Remove Hero widget, use only Container and ClipRRect
                Container(
                  decoration: const BoxDecoration(
                    borderRadius:
                        BorderRadius.vertical(top: Radius.circular(24)),
                  ),
                  child: ClipRRect(
                    borderRadius:
                        const BorderRadius.vertical(top: Radius.circular(24)),
                    child: imagePath.isNotEmpty
                        ? Image.network(
                            imagePath,
                            height: 200,
                            width: double.infinity,
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, stackTrace) =>
                                Container(
                              height: 200,
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: [
                                    Colors.grey.shade50,
                                    Colors.grey.shade100,
                                  ],
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                ),
                              ),
                              child: Center(
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      Icons.restaurant_menu,
                                      size: 48,
                                      color: Colors.grey.shade400,
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      'ไม่มีรูปภาพ',
                                      style: TextStyle(
                                        color: Colors.grey.shade500,
                                        fontSize: 14,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          )
                        : Container(
                            height: 200,
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [
                                  Colors.grey.shade50,
                                  Colors.grey.shade100,
                                ],
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                              ),
                            ),
                            child: Center(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.restaurant_menu,
                                    size: 48,
                                    color: Colors.grey.shade400,
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    'ไม่มีรูปภาพ',
                                    style: TextStyle(
                                      color: Colors.grey.shade500,
                                      fontSize: 14,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                  ),
                ),
                // Gradient overlay
                Positioned.fill(
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius:
                          const BorderRadius.vertical(top: Radius.circular(24)),
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.transparent,
                          Colors.black.withOpacity(0.1),
                        ],
                      ),
                    ),
                  ),
                ),
                // Discount badge
                Positioned(
                  top: 16,
                  right: 16,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          const Color(0xFFFF6B6B),
                          const Color(0xFFEE5A24),
                        ],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFFFF6B6B).withOpacity(0.4),
                          spreadRadius: 0,
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.local_fire_department,
                          color: Colors.white,
                          size: 16,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '${_calculateDiscountPercentage(originalPrice, discountedPrice)}% OFF',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (isClosed) ...[
                  Positioned.fill(
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.black.withOpacity(0.45),
                        borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(24)),
                      ),
                    ),
                  ),
                  Positioned.fill(
                    child: Center(
                      child: Text(
                        'ร้านปิด',
                        style: TextStyle(
                          color: Colors.red,
                          fontSize: 48,
                          fontWeight: FontWeight.bold,
                          shadows: [
                            Shadow(
                              color: Colors.black26,
                              blurRadius: 8,
                              offset: Offset(0, 2),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
            Padding(
              padding: const EdgeInsets.all(20.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    itemName,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF2D3748),
                      height: 1.3,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      GestureDetector(
                        onTap: () {
                          if (post['restaurant'] != null) {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => RestaurantFoodsDetail(
                                  restaurant: post['restaurant'],
                                  userId: widget.userId,
                                  email: widget.email,
                                ),
                              ),
                            );
                          }
                        },
                        child: Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(50),
                            border: Border.all(
                              color: Colors.white,
                              width: 3,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(0.1),
                                spreadRadius: 0,
                                blurRadius: 8,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: CircleAvatar(
                            backgroundImage: profileImagePath.isNotEmpty
                                ? NetworkImage(profileImagePath)
                                : null,
                            radius: 25,
                            backgroundColor: Colors.orange.shade50,
                            child: profileImagePath.isEmpty
                                ? Icon(Icons.store,
                                    size: 24, color: Colors.orange.shade400)
                                : null,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            RichText(
                              text: TextSpan(
                                children: [
                                  const TextSpan(
                                    text: 'ร้าน ',
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w600,
                                      color: Color(0xFF4A5568),
                                    ),
                                  ),
                                  TextSpan(
                                    text: shopName,
                                    style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.bold,
                                      color: Color.fromARGB(255, 255, 123, 0),
                                    ),
                                  ),
                                ],
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 4),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: const Color(0xFF48BB78).withOpacity(0.1),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color:
                                      const Color(0xFF48BB78).withOpacity(0.3),
                                  width: 1,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.inventory_2,
                                    size: 12,
                                    color: Color(0xFF48BB78),
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    'เหลือ $quantity ชิ้น',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: Color(0xFF48BB78),
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: Colors.grey.shade100,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              'ราคาเดิม ฿$originalPrice',
                              style: TextStyle(
                                fontSize: 11,
                                color: Colors.grey[600],
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [Color(0xFFFF6B6B), Color(0xFFEE5A24)],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                              borderRadius: BorderRadius.circular(16),
                              boxShadow: [
                                BoxShadow(
                                  color:
                                      const Color(0xFFFF6B6B).withOpacity(0.3),
                                  spreadRadius: 0,
                                  blurRadius: 8,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: Text(
                              '฿$discountedPrice',
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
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
      ),
    );
  }

  Widget _buildFreeFoodCard(
    BuildContext context, {
    required String imagePath,
    required String profileImagePath,
    required String itemName,
    required String shopName,
    required String quantity,
    required String originalPrice,
  }) {
    // Find the corresponding post data for navigation
    final post = _freeFoodRestaurants!.firstWhere(
      (p) => p['post_name'] == itemName,
      orElse: () => {},
    );
    final isClosed =
        post['restaurant'] != null && _isRestaurantClosed(post['restaurant']);

    return GestureDetector(
      onTap: () {
        if (post.isNotEmpty) {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => FoodsDetail(
                foodPost: post,
                userId: widget.userId,
                email: widget.email,
              ),
            ),
          );
        }
      },
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 24.0),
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
            BoxShadow(
              color: Colors.black.withOpacity(0.04),
              spreadRadius: 0,
              blurRadius: 8,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                Container(
                  decoration: const BoxDecoration(
                    borderRadius:
                        BorderRadius.vertical(top: Radius.circular(24)),
                  ),
                  child: ClipRRect(
                    borderRadius:
                        const BorderRadius.vertical(top: Radius.circular(24)),
                    child: imagePath.isNotEmpty
                        ? Image.network(
                            imagePath,
                            height: 200,
                            width: double.infinity,
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, stackTrace) =>
                                Container(
                              height: 200,
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: [
                                    Colors.green.shade50,
                                    Colors.green.shade100,
                                  ],
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                ),
                              ),
                              child: Center(
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      Icons.restaurant_menu,
                                      size: 48,
                                      color: Colors.green.shade400,
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      'ไม่มีรูปภาพ',
                                      style: TextStyle(
                                        color: Colors.green.shade600,
                                        fontSize: 14,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          )
                        : Container(
                            height: 200,
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [
                                  Colors.green.shade50,
                                  Colors.green.shade100,
                                ],
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                              ),
                            ),
                            child: Center(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.restaurant_menu,
                                    size: 48,
                                    color: Colors.green.shade400,
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    'ไม่มีรูปภาพ',
                                    style: TextStyle(
                                      color: Colors.green.shade600,
                                      fontSize: 14,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                  ),
                ),
                // Gradient overlay
                Positioned.fill(
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius:
                          const BorderRadius.vertical(top: Radius.circular(24)),
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.transparent,
                          Colors.black.withOpacity(0.1),
                        ],
                      ),
                    ),
                  ),
                ),
                // Free badge
                Positioned(
                  top: 16,
                  right: 16,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [
                          Color(0xFF10B981),
                          Color(0xFF059669),
                        ],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF10B981).withOpacity(0.4),
                          spreadRadius: 0,
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: const [
                        Text(
                          'ฟรี!',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (isClosed) ...[
                  Positioned.fill(
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.black.withOpacity(0.45),
                        borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(24)),
                      ),
                    ),
                  ),
                  Positioned.fill(
                    child: Center(
                      child: Text(
                        'ร้านปิด',
                        style: TextStyle(
                          color: Colors.red,
                          fontSize: 48,
                          fontWeight: FontWeight.bold,
                          shadows: [
                            Shadow(
                              color: Colors.black26,
                              blurRadius: 8,
                              offset: Offset(0, 2),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
            Padding(
              padding: const EdgeInsets.all(20.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    itemName,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF2D3748),
                      height: 1.3,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      GestureDetector(
                        onTap: () {
                          if (post['restaurant'] != null) {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => RestaurantFoodsDetail(
                                  restaurant: post['restaurant'],
                                  userId: widget.userId,
                                  email: widget.email,
                                ),
                              ),
                            );
                          }
                        },
                        child: Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(50),
                            border: Border.all(
                              color: Colors.white,
                              width: 3,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(0.1),
                                spreadRadius: 0,
                                blurRadius: 8,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: CircleAvatar(
                            backgroundImage: profileImagePath.isNotEmpty
                                ? NetworkImage(profileImagePath)
                                : null,
                            radius: 25,
                            backgroundColor: Colors.green.shade50,
                            child: profileImagePath.isEmpty
                                ? Icon(Icons.store,
                                    size: 24, color: Colors.green.shade400)
                                : null,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            RichText(
                              text: TextSpan(
                                children: [
                                  const TextSpan(
                                    text: 'ร้าน ',
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w600,
                                      color: Color(0xFF4A5568),
                                    ),
                                  ),
                                  TextSpan(
                                    text: shopName,
                                    style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.bold,
                                      color: Color.fromARGB(255, 255, 123, 0),
                                    ),
                                  ),
                                ],
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 4),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF59E0B).withOpacity(0.1),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color:
                                      const Color(0xFFF59E0B).withOpacity(0.3),
                                  width: 1,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.inventory_2,
                                    size: 12,
                                    color: Color(0xFFF59E0B),
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    'เหลือ $quantity ชิ้น',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: Color(0xFFF59E0B),
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: Colors.grey.shade100,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              'ราคาเดิม ฿$originalPrice',
                              style: TextStyle(
                                fontSize: 11,
                                color: Colors.grey[600],
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 8),
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [Color(0xFF10B981), Color(0xFF059669)],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                              borderRadius: BorderRadius.circular(16),
                              boxShadow: [
                                BoxShadow(
                                  color:
                                      const Color(0xFF10B981).withOpacity(0.3),
                                  spreadRadius: 0,
                                  blurRadius: 8,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: const [
                                Text(
                                  'ฟรี',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
                                  ),
                                ),
                              ],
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
      ),
    );
  }

  // Helper method to calculate discount percentage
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

  Widget _buildPaginationDots(int count, int currentPage) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 20.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: List.generate(count, (index) {
          return AnimatedContainer(
            duration: const Duration(milliseconds: 400),
            margin: const EdgeInsets.symmetric(horizontal: 5.0),
            width: index == currentPage ? 32.0 : 10.0,
            height: 10.0,
            decoration: BoxDecoration(
              gradient: index == currentPage
                  ? LinearGradient(
                      colors: [Colors.orange.shade400, Colors.orange.shade600])
                  : null,
              color: index == currentPage ? null : Colors.grey[300],
              borderRadius: BorderRadius.circular(6),
              boxShadow: index == currentPage
                  ? [
                      BoxShadow(
                        color: Colors.orange.withOpacity(0.4),
                        spreadRadius: 1,
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      ),
                    ]
                  : null,
            ),
          );
        }),
      ),
    );
  }

  Widget _buildFoodWasteSummary() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 24.0),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            const Color(0xFF667eea),
            const Color(0xFF764ba2),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF667eea).withOpacity(0.3),
            spreadRadius: 0,
            blurRadius: 24,
            offset: const Offset(0, 12),
          ),
          BoxShadow(
            color: Colors.black.withOpacity(0.08),
            spreadRadius: 0,
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Container(
        padding: const EdgeInsets.all(28.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: Colors.white.withOpacity(0.3),
                      width: 1,
                    ),
                  ),
                  child: const Icon(
                    Icons.eco_outlined,
                    color: Colors.white,
                    size: 28,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'ติดตามการช่วยลดขยะอาหารของคุณ',
                        style: TextStyle(
                          fontSize: 15,
                          color: Colors.white.withOpacity(0.9),
                          height: 1.3,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),

            // Stats Cards
            Row(
              children: [
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: Colors.white.withOpacity(0.2),
                        width: 1,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.savings_outlined,
                              color: Colors.white.withOpacity(0.9),
                              size: 20,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'ประหยัด',
                              style: TextStyle(
                                fontSize: 13,
                                color: Colors.white,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        _isLoadingSummary
                            ? const Text(
                                'กำลังโหลด...',
                                style: TextStyle(
                                  fontSize: 24,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                ),
                              )
                            : Text(
                                '₿${_totalSavedMoney.toStringAsFixed(0)}',
                                style: const TextStyle(
                                  fontSize: 24,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                ),
                              ),
                        Text(
                          'บาทแล้ว',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: Colors.white.withOpacity(0.2),
                        width: 1,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.restaurant_outlined,
                              color: Colors.white.withOpacity(0.9),
                              size: 20,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'ลดขยะ',
                              style: TextStyle(
                                fontSize: 13,
                                color: Colors.white,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        _isLoadingSummary
                            ? const Text(
                                'กำลังโหลด...',
                                style: TextStyle(
                                  fontSize: 24,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                ),
                              )
                            : Text(
                                '${_totalSavedWaste.toStringAsFixed(2)}',
                                style: const TextStyle(
                                  fontSize: 24,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                ),
                              ),
                        Text(
                          'กิโลกรัม',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 20),

            // Action Button
            Container(
              width: double.infinity,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.1),
                    spreadRadius: 0,
                    blurRadius: 8,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => UserStatementScreen(
                          userId: widget.userId,
                          email: widget.email,
                        ),
                      ),
                    );
                  },
                  borderRadius: BorderRadius.circular(16),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                const Color(0xFF667eea),
                                const Color(0xFF764ba2),
                              ],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(
                            Icons.analytics_outlined,
                            color: Colors.white,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'ดูรายงานแบบละเอียด',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.grey[800],
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'ขยะอาหารที่คุณลดได้',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: Colors.grey[600],
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: Colors.grey.shade100,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            Icons.arrow_forward_ios,
                            size: 16,
                            color: Colors.grey[600],
                          ),
                        ),
                      ],
                    ),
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
