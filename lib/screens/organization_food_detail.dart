import 'dart:convert';
import 'organization_food.dart';
import 'basket_organization.dart';
import 'reataurant_foods_org.dart';
import '../config/api_config.dart';
import 'oder_organization_detail.dart';
import 'package:flutter/material.dart';
import 'chat_organization_detail.dart';
import 'package:http/http.dart' as http;
import 'package:google_maps_flutter/google_maps_flutter.dart';

class OrganizationFoodDetailScreen extends StatefulWidget {
  final Map<String, dynamic> foodPost;
  final String organizationId;
  final String email;
  final VoidCallback? onCartChanged; // เพิ่ม callback

  const OrganizationFoodDetailScreen({
    Key? key,
    required this.foodPost,
    required this.organizationId,
    required this.email,
    this.onCartChanged, // เพิ่ม callback
  }) : super(key: key);

  @override
  State<OrganizationFoodDetailScreen> createState() =>
      _OrganizationFoodDetailScreenState();
}

class _OrganizationFoodDetailScreenState
    extends State<OrganizationFoodDetailScreen> with TickerProviderStateMixin {
  AnimationController? _animationController;
  Animation<double>? _fadeAnimation;
  Animation<Offset>? _slideAnimation;
  int _currentImageIndex = 0;
  PageController _pageController = PageController();
  GoogleMapController? _mapController;
  Set<Marker> _markers = {};
  int _cartQuantity = 1;
  int _cartCount = 0;

  @override
  void initState() {
    super.initState();
    _initializeAnimations();
    _createMarker();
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

  void _initializeAnimations() {
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );
    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _animationController!, curve: Curves.easeInOut),
    );
    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.3),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _animationController!,
      curve: Curves.elasticOut,
    ));
    _animationController?.forward();
  }

  void _createMarker() {
    final restaurant = widget.foodPost['restaurant'];
    if (restaurant != null &&
        restaurant['latitude'] != null &&
        restaurant['longitude'] != null) {
      final double lat =
          double.tryParse(restaurant['latitude'].toString()) ?? 0.0;
      final double lng =
          double.tryParse(restaurant['longitude'].toString()) ?? 0.0;
      _markers.add(
        Marker(
          markerId: MarkerId(restaurant['restaurants_id'].toString()),
          position: LatLng(lat, lng),
          infoWindow: InfoWindow(
            title: restaurant['restaurants_name'] ?? 'ร้านอาหาร',
            snippet: restaurant['address'] ?? '',
          ),
          icon:
              BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueOrange),
        ),
      );
    }
  }

  List<String> _getImageUrls() {
    List<String> images = [];
    if (widget.foodPost['img_path'] != null &&
        widget.foodPost['img_path'] is List &&
        (widget.foodPost['img_path'] as List).isNotEmpty) {
      for (var imgObj in widget.foodPost['img_path']) {
        if (imgObj['img_path'] != null) {
          images.add('${ApiConfig.baseUrl}${imgObj['img_path']}');
        }
      }
    }
    return images.isNotEmpty ? images : [''];
  }

  String _formatPostDateThai(String? postDate) {
    if (postDate == null || postDate.isEmpty) return '-';
    try {
      DateTime dateTime;
      try {
        dateTime = DateTime.parse(postDate);
      } catch (_) {
        final parts = postDate.split(' ');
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
          dateTime = DateTime(year, month, day, hour, minute, second);
        } else {
          return '-';
        }
      }
      const thaiMonths = [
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
      int yearTh = dateTime.year + 543;
      String monthStr = thaiMonths[dateTime.month];
      String dayStr = dateTime.day.toString();
      String hourStr = dateTime.hour.toString().padLeft(2, '0');
      String minuteStr = dateTime.minute.toString().padLeft(2, '0');
      return '$dayStr $monthStr $yearTh $hourStr:$minuteStr น.';
    } catch (e) {
      return '-';
    }
  }

  @override
  Widget build(BuildContext context) {
    final Map<String, dynamic>? restaurant = widget.foodPost['restaurant'];
    final List<String> imageUrls = _getImageUrls();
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
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      body: _fadeAnimation != null && _slideAnimation != null
          ? FadeTransition(
              opacity: _fadeAnimation!,
              child: SlideTransition(
                position: _slideAnimation!,
                child: CustomScrollView(
                  slivers: [
                    _buildSliverAppBar(imageUrls),
                    SliverToBoxAdapter(
                      child: Column(
                        children: [
                          _buildFoodInfo(restaurant),
                          const SizedBox(height: 8),
                          // ปุ่ม "แสดงอาหารเพิ่มเติม" และ "แชทร้าน"
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 24),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.start,
                              children: [
                                GestureDetector(
                                  onTap: () {
                                    final restaurant =
                                        widget.foodPost['restaurant'];
                                    if (restaurant != null) {
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (context) =>
                                              RestaurantFoodsOrg(
                                            restaurant: restaurant,
                                            organizationId:
                                                widget.organizationId,
                                            email: widget.email,
                                          ),
                                        ),
                                      );
                                    }
                                  },
                                  child: Container(
                                    decoration: BoxDecoration(
                                      color: Colors.grey.shade100,
                                      borderRadius: BorderRadius.circular(16),
                                      boxShadow: [
                                        BoxShadow(
                                          color: Colors.black.withOpacity(0.10),
                                          blurRadius: 6,
                                          offset: const Offset(0, 2),
                                        ),
                                      ],
                                    ),
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 14, vertical: 6),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(Icons.menu,
                                              color: Colors.black, size: 22),
                                          const SizedBox(width: 8),
                                          Text(
                                            'แสดงอาหารเพิ่มเติม',
                                            style: TextStyle(
                                              fontSize: 14,
                                              color: Colors.grey[700],
                                              fontWeight: FontWeight.w400,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                GestureDetector(
                                  onTap: () async {
                                    final restaurant =
                                        widget.foodPost['restaurant'];
                                    if (restaurant != null) {
                                      String organizationId =
                                          widget.organizationId;
                                      String organizationName = '';
                                      String organizationImg = '';
                                      // หากมีข้อมูลองค์กรใน foodPost ให้ใช้
                                      if (widget.foodPost['organization'] !=
                                          null) {
                                        final org =
                                            widget.foodPost['organization'];
                                        organizationName =
                                            org['organizations_name'] ?? '';
                                        organizationImg =
                                            org['image_url'] ?? '';
                                      }
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (context) =>
                                              ChatOrganizationDetail(
                                            organizationId: organizationId,
                                            email: widget.email,
                                            restaurantId:
                                                restaurant['restaurants_id']
                                                        ?.toString() ??
                                                    '',
                                            restaurantName: restaurant[
                                                    'restaurants_name'] ??
                                                '',
                                            restaurantImg:
                                                restaurant['image_url'] ?? '',
                                            organizationName: organizationName,
                                            organizationImg: organizationImg,
                                          ),
                                        ),
                                      );
                                    }
                                  },
                                  child: Container(
                                    decoration: BoxDecoration(
                                      color: Colors.grey.shade100,
                                      borderRadius: BorderRadius.circular(16),
                                      boxShadow: [
                                        BoxShadow(
                                          color: Colors.black.withOpacity(0.10),
                                          blurRadius: 6,
                                          offset: const Offset(0, 2),
                                        ),
                                      ],
                                    ),
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 14, vertical: 6),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(Icons.chat_bubble_outline,
                                              color: Colors.black, size: 22),
                                          const SizedBox(width: 8),
                                          Text(
                                            'แชทร้าน',
                                            style: TextStyle(
                                              fontSize: 14,
                                              color: Colors.grey[700],
                                              fontWeight: FontWeight.w400,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 8),
                          if (isClosed)
                            Padding(
                              padding: const EdgeInsets.all(24),
                              child: Container(
                                padding: const EdgeInsets.all(16),
                                decoration: BoxDecoration(
                                  color: Colors.red.shade50,
                                  borderRadius: BorderRadius.circular(16),
                                  border:
                                      Border.all(color: Colors.red.shade200),
                                ),
                                child: Row(
                                  children: [
                                    Icon(Icons.lock_clock,
                                        color: Colors.red[400]),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Text(
                                        'ร้านปิด ไม่สามารถส่งคำขอได้',
                                        style: TextStyle(
                                          color: Colors.red[600],
                                          fontWeight: FontWeight.bold,
                                          fontSize: 16,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          if (!isClosed) ...[
                            _buildRecommendationSection(),
                            _buildLocationSection(),
                            // ปุ่มเพิ่มลงตะกร้า + ตะกร้า
                            Padding(
                              padding: const EdgeInsets.all(24),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: ElevatedButton(
                                      onPressed: () {
                                        _showCartBottomSheet();
                                      },
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: const Color.fromARGB(
                                            255, 16, 163, 13),
                                        foregroundColor: Colors.white,
                                        padding: const EdgeInsets.symmetric(
                                            vertical: 16),
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(16),
                                        ),
                                        elevation: 4,
                                      ),
                                      child: Text(
                                        'เพิ่มลงตะกร้า',
                                        style: const TextStyle(
                                          fontSize: 18,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 16),
                                  Container(
                                    margin: const EdgeInsets.symmetric(
                                        horizontal: 2),
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(12),
                                      boxShadow: [
                                        BoxShadow(
                                          color:
                                              Colors.orange.withOpacity(0.12),
                                          blurRadius: 5,
                                          offset: const Offset(0, 1),
                                        ),
                                      ],
                                      border: Border.all(
                                        color: Colors.orange.withOpacity(0.12),
                                        width: 1,
                                      ),
                                    ),
                                    child: Stack(
                                      children: [
                                        IconButton(
                                          icon: const Icon(
                                              Icons.shopping_bag_outlined,
                                              color: Color(0xFFFF6B6B),
                                              size: 22),
                                          padding: const EdgeInsets.all(6),
                                          constraints: const BoxConstraints(),
                                          onPressed: () async {
                                            await Navigator.push(
                                              context,
                                              MaterialPageRoute(
                                                builder: (context) =>
                                                    BasketOrganizationScreen(
                                                  organizationId:
                                                      widget.organizationId,
                                                ),
                                              ),
                                            );
                                            _fetchCartCount();
                                          },
                                        ),
                                        if (_cartCount > 0)
                                          Positioned(
                                            right: 2,
                                            top: 2,
                                            child: Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      horizontal: 3,
                                                      vertical: 1),
                                              decoration: BoxDecoration(
                                                gradient: LinearGradient(
                                                  colors: [
                                                    Colors.red,
                                                    Colors.orange.shade400
                                                  ],
                                                  begin: Alignment.topLeft,
                                                  end: Alignment.bottomRight,
                                                ),
                                                borderRadius:
                                                    BorderRadius.circular(6),
                                                boxShadow: [
                                                  BoxShadow(
                                                    color: Colors.red
                                                        .withOpacity(0.3),
                                                    blurRadius: 2,
                                                    offset: const Offset(0, 1),
                                                  ),
                                                ],
                                                border: Border.all(
                                                    color: Colors.white,
                                                    width: 1),
                                              ),
                                              child: Text(
                                                _cartCount.toString(),
                                                style: const TextStyle(
                                                  color: Colors.white,
                                                  fontSize: 8,
                                                  fontWeight: FontWeight.bold,
                                                ),
                                                textAlign: TextAlign.center,
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                          if (isClosed) const SizedBox(height: 100),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            )
          : const Center(child: CircularProgressIndicator()),
    );
  }

  Widget _buildSliverAppBar(List<String> imageUrls) {
    return SliverAppBar(
      expandedHeight: 300,
      floating: false,
      pinned: true,
      backgroundColor: Colors.white,
      elevation: 0,
      leading: Container(
        margin: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.9),
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.1),
              spreadRadius: 1,
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: IconButton(
          icon: Icon(Icons.arrow_back_ios_new, color: Colors.grey[700]),
          onPressed: () => Navigator.pop(context), // กลับไปหน้าก่อนหน้า
        ),
      ),
      flexibleSpace: FlexibleSpaceBar(
        background: Stack(
          children: [
            PageView.builder(
              controller: _pageController,
              onPageChanged: (index) {
                setState(() {
                  _currentImageIndex = index;
                });
              },
              itemCount: imageUrls.length,
              itemBuilder: (context, index) {
                return imageUrls[index].isNotEmpty
                    ? Image.network(
                        imageUrls[index],
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) =>
                            _buildImagePlaceholder(),
                      )
                    : _buildImagePlaceholder();
              },
            ),
            if (imageUrls.length > 1)
              Positioned(
                bottom: 20,
                left: 0,
                right: 0,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(imageUrls.length, (index) {
                    return AnimatedContainer(
                      duration: const Duration(milliseconds: 300),
                      margin: const EdgeInsets.symmetric(horizontal: 4),
                      width: index == _currentImageIndex ? 24 : 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: index == _currentImageIndex
                            ? Colors.white
                            : Colors.white.withOpacity(0.5),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    );
                  }),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildImagePlaceholder() {
    return Container(
      color: Colors.grey.shade200,
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.restaurant_menu,
              size: 64,
              color: Colors.grey.shade400,
            ),
            const SizedBox(height: 16),
            Text(
              'ไม่มีรูปภาพ',
              style: TextStyle(
                color: Colors.grey.shade500,
                fontSize: 18,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFoodInfo(Map<String, dynamic>? restaurant) {
    return Container(
      margin: const EdgeInsets.all(24),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.08),
            spreadRadius: 0,
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GestureDetector(
            onTap: () {
              if (restaurant != null) {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => RestaurantFoodsOrg(
                      restaurant: restaurant,
                      organizationId: widget.organizationId,
                      email: widget.email,
                    ),
                  ),
                );
              }
            },
            child: Row(
              children: [
                CircleAvatar(
                  radius: 25,
                  backgroundImage: restaurant?['image_url'] != null
                      ? NetworkImage(
                          '${ApiConfig.baseUrl}${restaurant!['image_url']}')
                      : null,
                  backgroundColor: Colors.orange.shade50,
                  child: restaurant?['image_url'] == null
                      ? Icon(Icons.store, color: Colors.orange.shade400)
                      : null,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'จากร้าน',
                        style: TextStyle(
                          fontSize: 14,
                          color: Colors.grey[600],
                        ),
                      ),
                      Text(
                        restaurant?['restaurants_name'] ?? 'ไม่ได้ระบุชื่อร้าน',
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF2D3748),
                        ),
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      'โพสต์เมื่อ',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey[500],
                      ),
                    ),
                    Text(
                      _formatPostDateThai(
                          widget.foodPost['post_date']?.toString()),
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey[500],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Text(
                  widget.foodPost['post_name'] ?? 'ไม่ได้ระบุชื่ออาหาร',
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: Color.fromARGB(255, 0, 0, 0),
                  ),
                ),
              ),
              Text(
                'เหลือทั้งหมด ${widget.foodPost['post_quantity'] ?? 0}',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: Colors.red,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.grey.shade50,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: Colors.grey.shade200,
              ),
            ),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'ราคาปกติ',
                      style: TextStyle(
                        fontSize: 14,
                        color: Colors.grey[600],
                      ),
                    ),
                    Text(
                      '฿${widget.foodPost['price_normal'] ?? 0}',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        decoration: TextDecoration.lineThrough,
                        color: Colors.grey,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'ราคาพิเศษ',
                      style: TextStyle(
                        fontSize: 14,
                        color: Colors.green[600],
                      ),
                    ),
                    Text(
                      widget.foodPost['price_special'] == 0
                          ? 'ฟรี'
                          : '฿${widget.foodPost['price_special'] ?? 0}',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: Colors.green[600],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'ลดขยะอาหาร',
                      style: TextStyle(
                        fontSize: 14,
                        color: Colors.orange[600],
                      ),
                    ),
                    Text(
                      '${widget.foodPost['saved_waste'] ?? 0} กก.',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Colors.orange[600],
                      ),
                    ),
                  ],
                ),
                // วันหมดอายุ
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'วันหมดอายุ',
                      style: TextStyle(
                        fontSize: 14,
                        color: Colors.red[600],
                      ),
                    ),
                    Text(
                      widget.foodPost['expiration_date']?.toString() ?? '-',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: Colors.red[600],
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

  Widget _buildRecommendationSection() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            spreadRadius: 0,
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'คำแนะนำจากร้านอาหาร',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Color(0xFF2D3748),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            widget.foodPost['post_detail'] != null &&
                    widget.foodPost['post_detail'].toString().trim().isNotEmpty
                ? widget.foodPost['post_detail'].toString()
                : (widget.foodPost['restaurant']?['restaurants_name'] ?? ''),
            style: TextStyle(
              fontSize: 14,
              color: Colors.grey[700],
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLocationSection() {
    final restaurant = widget.foodPost['restaurant'];
    final double lat = restaurant != null && restaurant['latitude'] != null
        ? double.tryParse(restaurant['latitude'].toString()) ?? 13.7563
        : 13.7563;
    final double lng = restaurant != null && restaurant['longitude'] != null
        ? double.tryParse(restaurant['longitude'].toString()) ?? 100.5018
        : 100.5018;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            spreadRadius: 0,
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'สถานที่',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF2D3748),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            height: 200,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              color: Colors.grey.shade100,
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: GoogleMap(
                onMapCreated: (GoogleMapController controller) {
                  _mapController = controller;
                },
                initialCameraPosition: CameraPosition(
                  target: LatLng(lat, lng),
                  zoom: 15.0,
                ),
                markers: _markers,
                myLocationEnabled: false,
                myLocationButtonEnabled: false,
                zoomControlsEnabled: false,
                mapToolbarEnabled: false,
                onTap: (_) {
                  _openInMaps(lat, lng);
                },
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  restaurant?['restaurants_name'] ?? 'ร้านอาหาร',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF2D3748),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _openInMaps(double latitude, double longitude) async {
    final url =
        'https://www.google.com/maps/search/?api=1&query=$latitude,$longitude';
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('พิกัดร้านอาหาร'),
        content: Text('Latitude: $latitude\nLongitude: $longitude'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('ตกลง'),
          ),
        ],
      ),
    );
  }

  void _showRequestBottomSheet() {
    final maxQuantity = widget.foodPost['post_quantity'] ?? 0;
    int quantity = 1;
    TimeOfDay selectedTime = TimeOfDay.now();
    final restaurant = widget.foodPost['restaurant'];
    TimeOfDay? closeTime;
    String? closeTimeStr;
    if (restaurant != null && restaurant['close_time'] != null) {
      closeTimeStr = restaurant['close_time'].toString();
      final parts = closeTimeStr.split(':');
      if (parts.length >= 2) {
        final hour = int.tryParse(parts[0]) ?? 23;
        final minute = int.tryParse(parts[1]) ?? 59;
        closeTime = TimeOfDay(hour: hour, minute: minute);
      }
    }
    TimeOfDay? openTime;
    String? openTimeStr;
    if (restaurant != null && restaurant['open_time'] != null) {
      openTimeStr = restaurant['open_time'].toString();
      final parts = openTimeStr.split(':');
      if (parts.length >= 2) {
        final hour = int.tryParse(parts[0]) ?? 0;
        final minute = int.tryParse(parts[1]) ?? 0;
        openTime = TimeOfDay(hour: hour, minute: minute);
      }
    }
    showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (context) => StatefulBuilder(
              builder: (context, setModalState) => Container(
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
                      Row(
                        children: [
                          Container(
                            width: 80,
                            height: 80,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(12),
                              color: Colors.grey[200],
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: _getImageUrls().isNotEmpty &&
                                      _getImageUrls()[0].isNotEmpty
                                  ? Image.network(_getImageUrls()[0],
                                      fit: BoxFit.cover)
                                  : Icon(Icons.fastfood,
                                      color: Colors.grey, size: 32),
                            ),
                          ),
                          SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  widget.foodPost['post_name'] ??
                                      'ไม่ได้ระบุชื่ออาหาร',
                                  style: TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w600),
                                ),
                                SizedBox(height: 4),
                                Text(
                                  'จากร้าน ${widget.foodPost['restaurant']?['restaurants_name'] ?? ''}',
                                  style: TextStyle(
                                      fontSize: 12, color: Colors.grey[600]),
                                ),
                                SizedBox(height: 4),
                                Text(
                                  'เหลือ ${widget.foodPost['post_quantity'] ?? 0} ชิ้น',
                                  style: TextStyle(
                                      fontSize: 12, color: Colors.orange[600]),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: 24),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('จำนวน',
                                  style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w600)),
                              Text('เหลือ $maxQuantity ชิ้น',
                                  style: TextStyle(
                                      fontSize: 12, color: Colors.orange[600])),
                            ],
                          ),
                          Row(
                            children: [
                              Container(
                                width: 40,
                                height: 40,
                                decoration: BoxDecoration(
                                  border: Border.all(color: Colors.grey[300]!),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: IconButton(
                                  onPressed: () {
                                    if (quantity > 1) {
                                      setModalState(() {
                                        quantity--;
                                      });
                                    }
                                  },
                                  icon: Icon(Icons.remove, size: 20),
                                  padding: EdgeInsets.zero,
                                ),
                              ),
                              Container(
                                margin: EdgeInsets.symmetric(horizontal: 20),
                                child: Text(quantity.toString(),
                                    style: TextStyle(
                                        fontSize: 18,
                                        fontWeight: FontWeight.w600)),
                              ),
                              Container(
                                width: 40,
                                height: 40,
                                decoration: BoxDecoration(
                                  color: quantity >= maxQuantity
                                      ? Colors.grey
                                      : Colors.orange,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: IconButton(
                                  onPressed: quantity >= maxQuantity
                                      ? null
                                      : () {
                                          setModalState(() {
                                            quantity++;
                                          });
                                        },
                                  icon: Icon(Icons.add,
                                      size: 20, color: Colors.white),
                                  padding: EdgeInsets.zero,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      SizedBox(height: 24),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.start,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('เลือกเวลาที่จะเข้ารับ',
                                  style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w600)),
                              if (closeTime != null) ...[
                                SizedBox(height: 2),
                                Text(
                                    'รับได้ถึง ${closeTime.hour.toString().padLeft(2, '0')} : ${closeTime.minute.toString().padLeft(2, '0')} น.',
                                    style: TextStyle(
                                        fontSize: 13,
                                        color: Colors.red[400],
                                        fontWeight: FontWeight.w400)),
                              ],
                            ],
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
                                // เช็คเวลาปัจจุบัน
                                final now =
                                    TimeOfDay.fromDateTime(DateTime.now());
                                final pickedMinutes =
                                    picked.hour * 60 + picked.minute;
                                final nowMinutes = now.hour * 60 + now.minute;
                                // เช็คเวลาในอดีต
                                if (pickedMinutes < nowMinutes) {
                                  isInvalid = true;
                                  warningMsg =
                                      'ไม่สามารถเลือกเวลาในอดีตที่ผ่านมาแล้วได้';
                                }
                                // เช็คช่วงเวลาเปิด-ปิดร้าน
                                if (!isInvalid &&
                                    openTime != null &&
                                    closeTime != null) {
                                  final openMinutes =
                                      openTime.hour * 60 + openTime.minute;
                                  final closeMinutes =
                                      closeTime.hour * 60 + closeTime.minute;
                                  if (pickedMinutes < openMinutes ||
                                      pickedMinutes >= closeMinutes) {
                                    isInvalid = true;
                                    warningMsg =
                                        'กรุณาเลือกเวลาระหว่างร้านเปิดถึงร้านปิด';
                                  }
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
                                                Icon(
                                                    Icons.warning_amber_rounded,
                                                    color: Colors.red,
                                                    size: 48),
                                                const SizedBox(height: 12),
                                                Text('เลือกเวลาไม่ถูกต้อง',
                                                    style: TextStyle(
                                                        fontSize: 20,
                                                        fontWeight:
                                                            FontWeight.bold,
                                                        color: Colors.black),
                                                    textAlign:
                                                        TextAlign.center),
                                                const SizedBox(height: 8),
                                                if (openTime != null &&
                                                    closeTime != null) ...[
                                                  Text(
                                                      'ร้านเปิด ${openTime.hour.toString().padLeft(2, '0')} : ${openTime.minute.toString().padLeft(2, '0')} - ปิด ${closeTime.hour.toString().padLeft(2, '0')} : ${closeTime.minute.toString().padLeft(2, '0')}',
                                                      style: TextStyle(
                                                          fontWeight:
                                                              FontWeight.w500,
                                                          fontSize: 16),
                                                      textAlign:
                                                          TextAlign.center),
                                                  const SizedBox(height: 8),
                                                ],
                                                Text(warningMsg,
                                                    style: TextStyle(
                                                        color: Colors.grey,
                                                        fontSize: 14),
                                                    textAlign:
                                                        TextAlign.center),
                                                const SizedBox(height: 24),
                                                SizedBox(
                                                  width: double.infinity,
                                                  child: ElevatedButton(
                                                    onPressed: () =>
                                                        Navigator.of(context)
                                                            .pop(),
                                                    style: ElevatedButton
                                                        .styleFrom(
                                                      backgroundColor:
                                                          Colors.green,
                                                      foregroundColor:
                                                          Colors.white,
                                                      padding: const EdgeInsets
                                                          .symmetric(
                                                          vertical: 14),
                                                      shape:
                                                          RoundedRectangleBorder(
                                                              borderRadius:
                                                                  BorderRadius
                                                                      .circular(
                                                                          12)),
                                                    ),
                                                    child: const Text('ตกลง',
                                                        style: TextStyle(
                                                            fontSize: 16,
                                                            fontWeight:
                                                                FontWeight
                                                                    .bold)),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ));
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
                                    letterSpacing: 1.2),
                              ),
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: 24),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('ราคารวม',
                              style: TextStyle(
                                  fontSize: 16, fontWeight: FontWeight.w600)),
                          Text('ฟรี',
                              style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                  color:
                                      const Color.fromARGB(255, 12, 173, 12))),
                        ],
                      ),
                      SizedBox(height: 24),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: quantity > maxQuantity
                              ? null
                              : () async {
                                  Navigator.pop(context);
                                  await _submitOrganizationOrder(
                                    quantity: quantity,
                                    pickUpTime: selectedTime,
                                  );
                                },
                          label: Text(
                              quantity > maxQuantity
                                  ? 'จำนวนเกินขีดจำกัด'
                                  : 'ยืนยันคำขอ',
                              style: const TextStyle(
                                  fontSize: 16, fontWeight: FontWeight.bold)),
                          icon: const Icon(Icons.check, color: Colors.white),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: quantity > maxQuantity
                                ? Colors.grey
                                : Colors.green,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12)),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ));
  }

  Future<void> _submitOrganizationOrder({
    required int quantity,
    required TimeOfDay pickUpTime,
  }) async {
    final url = ApiConfig.baseUrl + '/oder_organizations.php';
    final organizationId = widget.organizationId;
    final restaurantId =
        widget.foodPost['restaurant']?['restaurants_id']?.toString() ?? '';
    final postId = widget.foodPost['post_id']?.toString() ?? '';
    final postQuantity = quantity.toString();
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
          'post_quantity': quantity.toString(),
          'pick_up_time': pickUpTimeStr,
          'order_nb': orderNb.toString(),
        },
      );
      if (response.statusCode == 201 || response.statusCode == 200) {
        // --- ดึง order ล่าสุดจาก backend แล้วไปหน้า OderOrganizationDetailScreen ---
        int? orderOrgId;
        try {
          final jsonResp = json.decode(response.body);
          if (jsonResp is Map &&
              jsonResp.containsKey('order_organizations_id')) {
            orderOrgId = jsonResp['order_organizations_id'] is int
                ? jsonResp['order_organizations_id']
                : int.tryParse(jsonResp['order_organizations_id'].toString());
          }
        } catch (_) {}
        if (orderOrgId != null) {
          // ดึงข้อมูล order ล่าสุด
          final orderResp = await http.get(
            Uri.parse(
                '${ApiConfig.baseUrl}/oder_organizations.php?order_organizations_id=$orderOrgId'),
            headers: {'Content-Type': 'application/json'},
          );
          if (orderResp.statusCode == 200) {
            final orderJson = json.decode(orderResp.body);
            if (orderJson is Map &&
                orderJson['data'] is List &&
                orderJson['data'].isNotEmpty) {
              final orderData = orderJson['data'][0];
              if (mounted) {
                Navigator.of(context).pushReplacement(
                  MaterialPageRoute(
                    builder: (_) => OderOrganizationDetailScreen(
                      order: orderData,
                      organizationId: widget.organizationId,
                      email: widget.email,
                    ),
                  ),
                );
                return;
              }
            }
          }
        }
        // fallback: แสดง dialog เดิม
        String message = 'ส่งคำขอสำเร็จ';
        try {
          final jsonResp = json.decode(response.body);
          if (jsonResp is Map && jsonResp.containsKey('message')) {
            message = jsonResp['message'].toString();
          }
        } catch (_) {}
        _showRequestSuccessDialog(message);
      } else {
        String errorMessage = 'เกิดข้อผิดพลาดในการส่งคำขอ';
        try {
          final jsonResp = json.decode(response.body);
          if (jsonResp is Map && jsonResp.containsKey('message')) {
            errorMessage = jsonResp['message'].toString();
          }
        } catch (_) {
          errorMessage += '\n${response.body}';
        }
        _showRequestSuccessDialog(errorMessage);
      }
    } catch (e) {
      _showRequestSuccessDialog('เกิดข้อผิดพลาดในการเชื่อมต่อ\n$e');
    }
  }

  void _showRequestSuccessDialog(String message) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          backgroundColor: const Color(0xFFF8ECE7),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.check_circle, color: Colors.green, size: 64),
              const SizedBox(height: 16),
              Text(message,
                  style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      color: Colors.black),
                  textAlign: TextAlign.center),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () => Navigator.of(context).pop(),
                  label: const Text('ตกลง',
                      style:
                          TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  icon: const SizedBox.shrink(),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _showCartBottomSheet() {
    final maxQuantity = widget.foodPost['post_quantity'] ?? 0;
    showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (context) => StatefulBuilder(
              builder: (context, setModalState) => Container(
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
                      // รูปภาพและชื่ออาหาร
                      Row(
                        children: [
                          Container(
                            width: 80,
                            height: 80,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(12),
                              color: Colors.grey[200],
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: _getImageUrls().isNotEmpty &&
                                      _getImageUrls()[0].isNotEmpty
                                  ? Image.network(
                                      _getImageUrls()[0],
                                      fit: BoxFit.cover,
                                      errorBuilder:
                                          (context, error, stackTrace) => Icon(
                                              Icons.fastfood,
                                              color: Colors.grey,
                                              size: 32),
                                    )
                                  : Icon(Icons.fastfood,
                                      color: Colors.grey, size: 32),
                            ),
                          ),
                          SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  widget.foodPost['post_name'] ??
                                      'ไม่ได้ระบุชื่ออาหาร',
                                  style: TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w600),
                                ),
                                SizedBox(height: 4),
                                Text(
                                  'จากร้าน ${widget.foodPost['restaurant']?['restaurants_name'] ?? ''}',
                                  style: TextStyle(
                                      fontSize: 12, color: Colors.grey[600]),
                                ),
                                SizedBox(height: 4),
                                Text(
                                  'เหลือ ${widget.foodPost['post_quantity'] ?? 0} ชิ้น',
                                  style: TextStyle(
                                      fontSize: 12, color: Colors.orange[600]),
                                ),
                              ],
                            ),
                          ),
                          // ราคาแสดงด้านขวา
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              if (widget.foodPost['price_normal'] > 0 &&
                                  widget.foodPost['price_normal'] !=
                                      widget.foodPost['price_special'])
                                Text(
                                  '฿${widget.foodPost['price_normal']}',
                                  style: TextStyle(
                                    fontSize: 14,
                                    color: Colors.grey[400],
                                    decoration: TextDecoration.lineThrough,
                                  ),
                                ),
                              Text(
                                widget.foodPost['price_special'] == 0
                                    ? 'ฟรี'
                                    : '฿${widget.foodPost['price_special']}',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.orange,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      SizedBox(height: 24),
                      // จำนวน
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('จำนวน',
                                  style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w600)),
                              Text('เหลือ $maxQuantity ชิ้น',
                                  style: TextStyle(
                                      fontSize: 12, color: Colors.orange[600])),
                            ],
                          ),
                          Row(
                            children: [
                              Container(
                                width: 40,
                                height: 40,
                                decoration: BoxDecoration(
                                  border: Border.all(color: Colors.grey[300]!),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: IconButton(
                                  onPressed: () {
                                    if (_cartQuantity > 1) {
                                      setModalState(() {
                                        _cartQuantity--;
                                      });
                                    }
                                  },
                                  icon: Icon(Icons.remove, size: 20),
                                  padding: EdgeInsets.zero,
                                ),
                              ),
                              Container(
                                margin: EdgeInsets.symmetric(horizontal: 20),
                                child: Text(
                                  _cartQuantity.toString(),
                                  style: TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w600),
                                ),
                              ),
                              Container(
                                width: 40,
                                height: 40,
                                decoration: BoxDecoration(
                                  color: _cartQuantity >= maxQuantity
                                      ? Colors.grey
                                      : Colors.orange,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: IconButton(
                                  onPressed: _cartQuantity >= maxQuantity
                                      ? null
                                      : () {
                                          setModalState(() {
                                            _cartQuantity++;
                                          });
                                        },
                                  icon: Icon(Icons.add,
                                      size: 20, color: Colors.white),
                                  padding: EdgeInsets.zero,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      SizedBox(height: 24),
                      // ราคารวม
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('ราคารวม',
                              style: TextStyle(
                                  fontSize: 16, fontWeight: FontWeight.w600)),
                          Text(
                            widget.foodPost['price_special'] == 0
                                ? 'ฟรี'
                                : '฿${(widget.foodPost['price_special'] * _cartQuantity).toStringAsFixed(0)}',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: const Color.fromARGB(255, 12, 173, 12),
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: 24),
                      // ปุ่มเพิ่มลงตะกร้า
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: _cartQuantity > maxQuantity
                              ? null
                              : () async {
                                  Navigator.pop(context);
                                  await _addToBasketOrganization();
                                },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _cartQuantity > maxQuantity
                                ? Colors.grey
                                : Colors.orange,
                            foregroundColor: Colors.white,
                            padding: EdgeInsets.symmetric(vertical: 16),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: Text(
                            _cartQuantity > maxQuantity
                                ? 'จำนวนเกินขีดจำกัด'
                                : 'เพิ่มลงตะกร้า $_cartQuantity ชิ้น',
                            style: TextStyle(
                                fontSize: 16, fontWeight: FontWeight.bold),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ));
  }

  Future<void> _addToBasketOrganization() async {
    final url = '${ApiConfig.baseUrl}basket_organization_add.php';
    final postId = widget.foodPost['post_id']?.toString() ?? '';
    final organizationId = widget.organizationId;
    final foodQuantity = _cartQuantity.toString();

    try {
      final response = await http.post(
        Uri.parse(url),
        headers: {
          'Content-Type': 'application/x-www-form-urlencoded',
        },
        body: {
          'organizations_id': organizationId,
          'post_id': postId,
          'food_quantity': foodQuantity,
        },
      );

      if (response.statusCode == 201 || response.statusCode == 200) {
        String message = 'เพิ่มลงตะกร้าองค์กรสำเร็จ';
        try {
          final jsonResp = json.decode(response.body);
          if (jsonResp is Map && jsonResp.containsKey('message')) {
            message = jsonResp['message'].toString();
          }
        } catch (_) {}
        // ไม่ต้องลด widget.foodPost['post_quantity'] ในหน้ารายละเอียดนี้
        _showCartSuccessDialog(message);
        await _fetchCartCount();
        setState(() {});
        if (widget.onCartChanged != null) {
          widget.onCartChanged!();
        }
      } else {
        String errorMessage = 'เกิดข้อผิดพลาดในการเพิ่มลงตะกร้าองค์กร';
        try {
          final jsonResp = json.decode(response.body);
          if (jsonResp is Map && jsonResp.containsKey('message')) {
            errorMessage = jsonResp['message'].toString();
          }
        } catch (_) {
          errorMessage += '\n${response.body}';
        }
        _showCartSuccessDialog(errorMessage);
      }
    } catch (e) {
      _showCartSuccessDialog('เกิดข้อผิดพลาดในการเชื่อมต่อ\n$e');
    }
  }

  void _showCartSuccessDialog(String message) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          backgroundColor: const Color(0xFFF8ECE7),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.check_circle, color: Colors.green, size: 64),
              const SizedBox(height: 16),
              Text(
                message,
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
                child: ElevatedButton.icon(
                  onPressed: () async {
                    Navigator.of(context).pop();
                    final result = await Navigator.push<bool>(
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
                  label: const Text(
                    'ตกลง',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  icon: const Icon(Icons.shopping_bag_outlined,
                      color: Colors.white),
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
        );
      },
    );
  }
}
