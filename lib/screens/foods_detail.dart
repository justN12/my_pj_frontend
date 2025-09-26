import 'dart:convert';
import 'chat_user_detail.dart';
import 'package:intl/intl.dart';
import '../config/api_config.dart';
import 'reataurant_foods_detail.dart';
import 'package:flutter/material.dart';
import '../user_button/user_noti.dart';
import 'package:http/http.dart' as http;
import 'package:geolocator/geolocator.dart';
import 'oder_user.dart'; // <--- เพิ่มบรรทัดนี้
import 'basket.dart'; // <--- นำเข้า BasketScreen
import 'package:google_maps_flutter/google_maps_flutter.dart';

class FoodsDetail extends StatefulWidget {
  final Map<String, dynamic> foodPost;
  final String userId;
  final String email;

  const FoodsDetail({
    super.key,
    required this.foodPost,
    required this.userId,
    required this.email,
  });

  @override
  State<FoodsDetail> createState() => _FoodsDetailState();
}

class _FoodsDetailState extends State<FoodsDetail>
    with TickerProviderStateMixin {
  AnimationController? _animationController;
  Animation<double>? _fadeAnimation;
  Animation<Offset>? _slideAnimation;
  bool _isLoading = false;
  int _currentImageIndex = 0;
  PageController _pageController = PageController();
  GoogleMapController? _mapController;
  Set<Marker> _markers = {};
  Position? _currentPosition;
  String _distance = 'กำลังคำนวณ...';
  int _cartQuantity = 1;

  @override
  void initState() {
    super.initState();
    _initializeAnimations();
    _createMarker();
    _getCurrentLocation();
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

  @override
  void dispose() {
    _animationController?.dispose();
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _getCurrentLocation() async {
    try {
      Position position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );
      setState(() {
        _currentPosition = position;
        _calculateDistance();
      });
    } catch (e) {
      print('Error getting location: $e');
      setState(() {
        _distance = 'ไม่สามารถระบุระยะทางได้';
      });
    }
  }

  void _calculateDistance() {
    final restaurant = widget.foodPost['restaurant'];
    if (restaurant != null &&
        restaurant['latitude'] != null &&
        restaurant['longitude'] != null &&
        _currentPosition != null) {
      final double restLat =
          double.tryParse(restaurant['latitude'].toString()) ?? 0.0;
      final double restLng =
          double.tryParse(restaurant['longitude'].toString()) ?? 0.0;

      if (restLat != 0.0 && restLng != 0.0) {
        double distanceInMeters = Geolocator.distanceBetween(
          _currentPosition!.latitude,
          _currentPosition!.longitude,
          restLat,
          restLng,
        );

        double distanceInKm = distanceInMeters / 1000;

        setState(() {
          if (distanceInKm < 1) {
            _distance = '${(distanceInMeters).round()} ม.';
          } else {
            _distance = '${distanceInKm.toStringAsFixed(1)} กม.';
          }
        });
      } else {
        setState(() {
          _distance = 'ไม่สามารถระบุระยะทางได้';
        });
      }
    }
  }

  List<String> _getImageUrls() {
    List<String> images = [];
    // Use all images from img_path array if available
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

  String _formatPostDate(String? postDate) {
    if (postDate == null || postDate.isEmpty) return 'ไม่ระบุวันที่';

    try {
      DateTime dateTime = DateTime.parse(postDate);
      return DateFormat('dd/MM/yyyy HH:mm').format(dateTime);
    } catch (e) {
      return 'ไม่ระบุวันที่';
    }
  }

  String _formatPostDateThai(String? postDate) {
    if (postDate == null || postDate.isEmpty) return 'ไม่ระบุวันที่';
    try {
      // Try parse as ISO first, if fail, parse as dd/MM/yyyy HH:mm:ss
      DateTime dateTime;
      try {
        dateTime = DateTime.parse(postDate);
      } catch (_) {
        // Parse as dd/MM/yyyy HH:mm:ss (API format)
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
          return 'ไม่ระบุวันที่';
        }
      }
      // ไม่ต้องบวก 7 ชั่วโมง เพราะข้อมูล API เป็นเวลาท้องถิ่นไทยแล้ว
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
      int year = dateTime.year + 543;
      String month = thaiMonths[dateTime.month];
      String day = dateTime.day.toString();
      String hour = dateTime.hour.toString().padLeft(2, '0');
      String minute = dateTime.minute.toString().padLeft(2, '0');
      return '$day $month $year $hour:$minute น.';
    } catch (e) {
      return 'ไม่ระบุวันที่';
    }
  }

  String _formatExpirationDateThai(String? expirationDate) {
    if (expirationDate == null || expirationDate.isEmpty)
      return 'ไม่ระบุวันหมดอายุ';
    try {
      // Parse as dd/MM/yyyy HH:mm:ss
      final parts = expirationDate.split(' ');
      final dateParts = parts[0].split('/');
      final timeParts =
          parts.length > 1 ? parts[1].split(':') : ['00', '00', '00'];
      if (dateParts.length == 3 && timeParts.length >= 2) {
        int day = int.parse(dateParts[0]);
        int monthNum = int.parse(dateParts[1]);
        int year = int.parse(dateParts[2]);
        int hour = int.parse(timeParts[0]);
        int minute = int.parse(timeParts[1]);
        int second = timeParts.length > 2 ? int.parse(timeParts[2]) : 0;
        final dateTime = DateTime(year, monthNum, day, hour, minute, second);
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
      }
      return 'ไม่ระบุวันหมดอายุ';
    } catch (e) {
      return 'ไม่ระบุวันหมดอายุ';
    }
  }

  @override
  Widget build(BuildContext context) {
    final Map<String, dynamic>? restaurant = widget.foodPost['restaurant'];
    final List<String> imageUrls = _getImageUrls();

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
                          // ปุ่ม "แสดงอาหารเพิ่มเติม" และ "แชทกับร้านอาหาร"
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
                                              RestaurantFoodsDetail(
                                            restaurant: restaurant,
                                            userId: widget.userId,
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
                                      try {
                                        final chatApiUrl =
                                            '${ApiConfig.baseUrl}${ApiConfig.getChatUser}?restaurants_id=${restaurant['restaurants_id']}&user_id=${widget.userId}';
                                        final response = await http
                                            .get(Uri.parse(chatApiUrl));
                                        if (response.statusCode == 200) {
                                          final chatJson =
                                              json.decode(response.body);
                                          final chatList = (chatJson is Map &&
                                                  chatJson['data'] is List)
                                              ? chatJson['data']
                                              : (chatJson is List
                                                  ? chatJson
                                                  : []);
                                          // ไม่ต้องเช็ค hasMessage แล้ว ให้เข้าแชทได้เสมอ
                                          Navigator.push(
                                            context,
                                            MaterialPageRoute(
                                              builder: (context) =>
                                                  ChatUserDetail(
                                                restaurantId:
                                                    restaurant['restaurants_id']
                                                            ?.toString() ??
                                                        '',
                                                restaurantName: restaurant[
                                                        'restaurants_name'] ??
                                                    '',
                                                restaurantImg:
                                                    restaurant['image_url'] ??
                                                        '',
                                                userId: widget.userId,
                                                email: widget.email,
                                              ),
                                            ),
                                          );
                                        } else {
                                          try {
                                            final err =
                                                json.decode(response.body);
                                            final msg = (err is Map &&
                                                    err['message'] != null)
                                                ? err['message'].toString()
                                                : 'ไม่สามารถโหลดข้อมูลแชทได้ (รหัส ${response.statusCode})';
                                            ScaffoldMessenger.of(context)
                                                .showSnackBar(
                                              SnackBar(content: Text(msg)),
                                            );
                                          } catch (_) {
                                            ScaffoldMessenger.of(context)
                                                .showSnackBar(
                                              SnackBar(
                                                content: Text(
                                                    'ไม่สามารถโหลดข้อมูลแชทได้ (รหัส ${response.statusCode})'),
                                              ),
                                            );
                                          }
                                        }
                                      } catch (e) {
                                        ScaffoldMessenger.of(context)
                                            .showSnackBar(
                                          SnackBar(
                                            content: Text(
                                                'เกิดข้อผิดพลาดในการโหลดข้อมูลแชท: $e'),
                                          ),
                                        );
                                      }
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
                                        'ร้านปิดแล้ว ไม่สามารถสั่งซื้อหรือส่งคำขอได้',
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
                            _buildActionButtons(),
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
          onPressed: () => Navigator.pop(context),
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
            // Image indicators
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
                    builder: (context) => RestaurantFoodsDetail(
                      restaurant: restaurant,
                      userId: widget.userId,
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
                // เพิ่มแสดงวันหมดอายุ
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
                      _formatExpirationDateThai(
                          widget.foodPost['expiration_date']?.toString()),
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
              Row(
                children: [
                  Icon(Icons.near_me, size: 16, color: Colors.orange.shade600),
                  const SizedBox(width: 4),
                  Text(
                    _distance,
                    style: TextStyle(
                      fontSize: 14,
                      color: Colors.orange.shade600,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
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
                myLocationEnabled: true,
                myLocationButtonEnabled: false,
                zoomControlsEnabled: false,
                mapToolbarEnabled: false,
                onTap: (_) {
                  // Open in external map app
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
              // ลบ TextButton.icon 'นำทาง' ออก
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

  Widget _buildActionButtons() {
    final isFree = (widget.foodPost['price_special'] == 0 ||
        widget.foodPost['price_special'] == '0');
    final int cartCount = UserNoti.cartCount;
    return Container(
      margin: const EdgeInsets.all(24),
      child: Row(
        children: [
          Expanded(
            child: ElevatedButton(
              onPressed: _isLoading
                  ? null
                  : () {
                      _showCartBottomSheet();
                    },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color.fromARGB(255, 16, 163, 13),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                elevation: 4,
              ),
              child: _isLoading
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 2,
                      ),
                    )
                  : Text(
                      'เพิ่มลงตะกร้า',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
            ),
          ),
          const SizedBox(width: 16),
          // ปุ่มตะกร้าแบบเดียวกับ user_noti.dart
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 2),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(
                  color: Colors.orange.withOpacity(0.12),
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
                  icon: const Icon(Icons.shopping_bag_outlined,
                      color: Color(0xFFFF6B6B), size: 22),
                  padding: const EdgeInsets.all(6),
                  constraints: const BoxConstraints(),
                  onPressed: () async {
                    await Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => BasketScreen(
                          userId: widget.userId,
                        ),
                      ),
                    );
                    // Refresh cart count after returning from basket
                    setState(() {}); // update UI immediately
                    UserNoti.refreshCartCountForUser(widget.userId);
                  },
                ),
                if (cartCount > 0)
                  Positioned(
                    right: 2,
                    top: 2,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 3, vertical: 1),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [Colors.red, Colors.orange.shade400],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(6),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.red.withOpacity(0.3),
                            blurRadius: 2,
                            offset: const Offset(0, 1),
                          ),
                        ],
                        border: Border.all(color: Colors.white, width: 1),
                      ),
                      child: Text(
                        cartCount.toString(),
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
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                SizedBox(height: 4),
                                Text(
                                  'จากร้าน ${widget.foodPost['restaurant']?['restaurants_name'] ?? ''}',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.grey[600],
                                  ),
                                ),
                                SizedBox(height: 4),
                                Text(
                                  'เหลือ ${widget.foodPost['post_quantity'] ?? 0} ชิ้น',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.orange[600],
                                  ),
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
                              Text(
                                'จำนวน',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                'เหลือ $maxQuantity ชิ้น',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.orange[600],
                                ),
                              ),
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
                                    fontWeight: FontWeight.w600,
                                  ),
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
                          Text(
                            'ราคารวม',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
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
                                  await _addToBasket();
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
            ));
  }

  Future<void> _addToBasket() async {
    final url = ApiConfig.baseUrl + ApiConfig.basketAdd;
    final postId = widget.foodPost['post_id']?.toString() ?? '';
    final userId = widget.userId;
    final foodQuantity = _cartQuantity.toString();

    try {
      final response = await http.post(
        Uri.parse(url),
        headers: {
          'Content-Type': 'application/x-www-form-urlencoded',
        },
        body: {
          'user_id': userId,
          'post_id': postId,
          'food_quantity': foodQuantity,
        },
      );

      print('basket_add.php status: ${response.statusCode}');
      print('basket_add.php body: ${response.body}');

      if (response.statusCode == 201 || response.statusCode == 200) {
        final resp = response.body;
        String message = 'เพิ่มลงตะกร้าสำเร็จ';
        try {
          final jsonResp = json.decode(resp);
          if (jsonResp is Map && jsonResp.containsKey('message')) {
            message = jsonResp['message'].toString();
          }
        } catch (_) {}

        setState(() {
          widget.foodPost['post_quantity'] =
              (widget.foodPost['post_quantity'] ?? 0) - _cartQuantity;
        });

        _showCartSuccessDialog(message); // เปลี่ยนจาก _showSuccessDialog

        await UserNoti.refreshCartCountForUser(widget.userId);
        setState(() {}); // update UI after refresh

        // รีเฟรชข้อมูลโพสต์ (เช่น refreshPostsData)
        if (mounted && (ModalRoute.of(context)?.settings.arguments is Map)) {
          final args = ModalRoute.of(context)!.settings.arguments as Map;
          final Function? refreshPostsData =
              args['refreshPostsData'] as Function?;
          if (refreshPostsData != null) {
            refreshPostsData();
          }
        }
      } else {
        String errorMessage = 'เกิดข้อผิดพลาดในการเพิ่มลงตะกร้า';
        try {
          final jsonResp = json.decode(response.body);
          if (jsonResp is Map && jsonResp.containsKey('message')) {
            errorMessage = jsonResp['message'].toString();
          }
        } catch (_) {
          errorMessage += '\n${response.body}';
        }
        _showCartSuccessDialog(errorMessage); // เปลี่ยนจาก _showSuccessDialog
      }
    } catch (e) {
      print('basket_add.php error: $e');
      _showCartSuccessDialog(
          'เกิดข้อผิดพลาดในการเชื่อมต่อ\n$e'); // เปลี่ยนจาก _showSuccessDialog
    }
  }

  Future<void> _submitOrder({
    required int quantity,
    required TimeOfDay pickUpTime,
  }) async {
    final canOrderResult = await _canOrderQuantityWithDetail(quantity);
    if (!canOrderResult['canOrder']) {
      _showOrderSuccessDialog(
        'คุณสั่งเกินจำนวนที่มีอยู่ในระบบ',
        ordered: canOrderResult['ordered'],
        canOrder: canOrderResult['canOrderAmount'],
      );
      return;
    }
    final url = ApiConfig.baseUrl + '/order_user.php';
    final userId = widget.userId;
    final restaurantId =
        widget.foodPost['restaurant']?['restaurants_id']?.toString() ?? '';
    final postId = widget.foodPost['post_id']?.toString() ?? '';
    final postQuantity = quantity.toString();
    final pickUpTimeStr =
        '${pickUpTime.hour.toString().padLeft(2, '0')}:${pickUpTime.minute.toString().padLeft(2, '0')}:00';

    try {
      final response = await http.post(
        Uri.parse(url),
        headers: {
          'Content-Type': 'application/json',
        },
        body: json.encode({
          'user_id': userId,
          'restaurant_id': restaurantId,
          'post_id': postId,
          'post_quantity': postQuantity,
          'pick_up_time': pickUpTimeStr,
        }),
      );

      if (response.statusCode == 201 || response.statusCode == 200) {
        String message = 'ส่งคำสั่งซื้อสำเร็จ';
        int? orderUserId;
        try {
          final jsonResp = json.decode(response.body);
          if (jsonResp is Map) {
            if (jsonResp.containsKey('message')) {
              message = jsonResp['message'].toString();
            }
            if (jsonResp.containsKey('order_user_id')) {
              orderUserId = jsonResp['order_user_id'] is int
                  ? jsonResp['order_user_id']
                  : int.tryParse(jsonResp['order_user_id'].toString());
            }
          }
        } catch (_) {}
        _showOrderSuccessDialog(
          message,
          onOk: orderUserId != null
              ? () async {
                  // ดึงข้อมูล order ล่าสุด
                  final orderResp = await http.get(
                    Uri.parse(
                        '${ApiConfig.baseUrl}${ApiConfig.orderUser}?order_user_id=$orderUserId'),
                    headers: ApiConfig.headers,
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
                            builder: (_) => OderUserScreen(
                              order: orderData,
                              userId: widget.userId,
                              email: widget.email,
                            ),
                          ),
                        );
                      }
                      return;
                    }
                  }
                  // fallback: กลับหน้าหลัก
                  if (mounted) Navigator.of(context).pop();
                }
              : null,
        );
        UserNoti.refreshCartCountForUser(widget.userId);
      } else {
        String errorMessage = 'เกิดข้อผิดพลาดในการส่งคำสั่งซื้อ';
        try {
          final jsonResp = json.decode(response.body);
          if (jsonResp is Map && jsonResp.containsKey('message')) {
            errorMessage = jsonResp['message'].toString();
          }
        } catch (_) {
          errorMessage += '\n${response.body}';
        }
        _showOrderSuccessDialog(errorMessage);
      }
    } catch (e) {
      _showOrderSuccessDialog('เกิดข้อผิดพลาดในการเชื่อมต่อ\n$e');
    }
  }

  // แจ้งเตือนสำหรับ "เพิ่มเข้าตะกร้า"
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
              Icon(
                Icons.check_circle,
                color: Colors.green,
                size: 64,
              ),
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
                    // ไปหน้า BasketScreen
                    final result = await Navigator.push<bool>(
                      context,
                      MaterialPageRoute(
                        builder: (context) => BasketScreen(
                          userId: widget.userId,
                          onCartChanged: () async {
                            setState(() {});
                          },
                        ),
                      ),
                    );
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

  // แจ้งเตือนสำหรับ "ส่งคำสั่งซื้อ/คำขอ"
  void _showOrderSuccessDialog(String message,
      {VoidCallback? onOk, int? ordered, int? canOrder}) {
    final isFree = (widget.foodPost['price_special'] == 0 ||
        widget.foodPost['price_special'] == '0');
    final displayMessage = isFree
        ? (message == 'Order created successfully' ? 'คำขอสำเร็จ' : message)
        : (message == 'Order created successfully'
            ? 'ส่งคำสั่งซื้อสำเร็จ'
            : message);

    final isWarning = message.trim() == 'คุณสั่งเกินจำนวนที่มีอยู่ในระบบ';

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
              Icon(
                isWarning ? Icons.warning_amber_rounded : Icons.check_circle,
                color: isWarning ? Colors.amber : Colors.green,
                size: 64,
              ),
              const SizedBox(height: 16),
              Text(
                displayMessage,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: Colors.black,
                ),
                textAlign: TextAlign.center,
              ),
              // เพิ่มรายละเอียดเมื่อสั่งเกินจำนวน
              if (isWarning && ordered != null && canOrder != null) ...[
                const SizedBox(height: 12),
                Text(
                  'คุณสั่งไปแล้ว $ordered ชิ้น\nสั่งเพิ่มได้อีก $canOrder ชิ้น',
                  style: const TextStyle(
                    fontSize: 16,
                    color: Colors.red,
                    fontWeight: FontWeight.w500,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () {
                    Navigator.of(context).pop();
                    if (onOk != null) onOk();
                  },
                  label: const Text(
                    'ตกลง',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  icon: const SizedBox.shrink(),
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

  void _showConfirmOrderDialog() {
    final isFree = widget.foodPost['price_special'] == 0;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        contentPadding:
            const EdgeInsets.symmetric(vertical: 32, horizontal: 24),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.check_circle, color: Colors.green, size: 72),
            const SizedBox(height: 12),
            Text(
              isFree ? 'ยืนยันคำขอ !' : 'ยืนยันคำสั่งซื้อ !',
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 22,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            Text(
              isFree
                  ? 'คุณต้องการยืนยันคำขอใช่หรือไม่ ?'
                  : 'คุณต้องการยืนยันคำสั่งซื้อใช่หรือไม่ ?',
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
                  _showOrderSuccessDialog(
                      isFree ? 'ส่งคำขอสำเร็จ' : 'ส่งคำสั่งซื้อสำเร็จ');
                  // TODO: เพิ่มฟังก์ชันส่งคำสั่งซื้อจริงที่นี่
                },
                icon: const Icon(Icons.check, color: Colors.white),
                label: const Text(
                  'ยืนยันคำสั่งซื้อ',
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

  void _showOrderBottomSheet() {
    final isFree = (widget.foodPost['price_special'] == 0 ||
        widget.foodPost['price_special'] == '0');
    final maxQuantity = widget.foodPost['post_quantity'] ?? 0;
    int quantity = 1;
    TimeOfDay selectedTime = TimeOfDay.now();

    // --- NEW: Get close_time from restaurant and parse as TimeOfDay ---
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
    // ---------------------------------------------------------------

    // --- NEW: Get open_time from restaurant and parse as TimeOfDay ---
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
    // ---------------------------------------------------------------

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
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                SizedBox(height: 4),
                                Text(
                                  'จากร้าน ${widget.foodPost['restaurant']?['restaurants_name'] ?? ''}',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.grey[600],
                                  ),
                                ),
                                SizedBox(height: 4),
                                Text(
                                  'เหลือ ${widget.foodPost['post_quantity'] ?? 0} ชิ้น',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.orange[600],
                                  ),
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
                              Text(
                                'จำนวน',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                'เหลือ $maxQuantity ชิ้น',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.orange[600],
                                ),
                              ),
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
                                child: Text(
                                  quantity.toString(),
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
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

                      // เวลาเข้ารับ (label + picker in one row)
                      Row(
                        mainAxisAlignment: MainAxisAlignment.start,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'เลือกเวลาที่จะเข้ารับ',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              if (closeTime != null) ...[
                                SizedBox(height: 2),
                                Text(
                                  'รับได้ถึง ${closeTime.hour.toString().padLeft(2, '0')} : ${closeTime.minute.toString().padLeft(2, '0')} น.',
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: Colors.red[400],
                                    fontWeight: FontWeight.w400,
                                  ),
                                ),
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
                                final now =
                                    TimeOfDay.fromDateTime(DateTime.now());
                                final pickedMinutes =
                                    picked.hour * 60 + picked.minute;
                                final nowMinutes = now.hour * 60 + now.minute;
                                if (pickedMinutes < nowMinutes) {
                                  isInvalid = true;
                                  warningMsg =
                                      'ไม่สามารถเลือกเวลาในอดีตที่ผ่านมาแล้วได้';
                                }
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
                                                  BorderRadius.circular(16),
                                            ),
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
                                  letterSpacing: 1.2,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: 24),
                      // ราคารวม
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'ราคารวม',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            widget.foodPost['price_special'] == 0
                                ? 'ฟรี'
                                : '฿${(widget.foodPost['price_special'] * quantity).toStringAsFixed(0)}',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: const Color.fromARGB(255, 12, 173, 12),
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: 24),

                      // ปุ่มยืนยัน/ยกเลิก
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: quantity > maxQuantity
                              ? null
                              : () async {
                                  // --- เช็คแค่ยอดคงเหลือ ไม่ต้องเช็ค ordered ---
                                  if (quantity > maxQuantity) {
                                    Navigator.pop(context);
                                    _showOrderSuccessDialog(
                                      'คุณสั่งเกินจำนวนที่มีอยู่ในระบบ',
                                      ordered: 0,
                                      canOrder: maxQuantity,
                                    );
                                    return;
                                  }
                                  Navigator.pop(context);
                                  setState(() {
                                    _isLoading = true;
                                  });
                                  await _submitOrder(
                                    quantity: quantity,
                                    pickUpTime: selectedTime,
                                  );
                                  setState(() {
                                    _isLoading = false;
                                  });
                                },
                          label: Text(
                            quantity > maxQuantity
                                ? 'จำนวนเกินขีดจำกัด'
                                : (isFree ? 'ยืนยันคำขอ' : 'ยืนยันคำสั่งซื้อ'),
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: quantity > maxQuantity
                                ? Colors.grey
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
              ),
            ));
  }

  // เพิ่มฟังก์ชันแจ้งเตือนเวลาเข้ารับเกินเวลาร้านปิด
  void _showPickUpTimeWarningDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        backgroundColor: const Color(0xFFF8ECE7),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.warning_amber_rounded, color: Colors.amber, size: 64),
            const SizedBox(height: 16),
            const Text(
              'โปรดเลือกเวลาที่ร้านเปิด',
              style: TextStyle(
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
                onPressed: () => Navigator.of(context).pop(),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.green,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text(
                  'ตกลง',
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
    );
  }

  // ปรับฟังก์ชันนี้ให้ return canOrder จากยอดคงเหลือเท่านั้น
  Future<Map<String, dynamic>> _canOrderQuantityWithDetail(int quantity) async {
    final maxQuantity = widget.foodPost['post_quantity'] ?? 0;
    bool canOrder = quantity <= maxQuantity;
    return {
      'canOrder': canOrder,
      'ordered': 0,
      'canOrderAmount': maxQuantity,
    };
  }
}
