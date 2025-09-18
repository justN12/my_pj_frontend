import 'package:flutter/material.dart';
import '../screens/restaurant_post.dart';
import '../screens/chat_restaurants.dart';
import '../screens/home_restaurants.dart';
import '../screens/settings_restaurants.dart';
import '../screens/oder_restaurant.dart'; // ตรวจสอบชื่อไฟล์และคลาสให้ถูกต้อง

class RestaurantNavbar extends StatelessWidget {
  final String restaurantId;
  final String email;
  final int currentIndex;

  const RestaurantNavbar({
    Key? key,
    required this.restaurantId,
    required this.email,
    required this.currentIndex,
  }) : super(key: key);

  void _onTap(BuildContext context, int index) {
    if (index == 0) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (context) => HomeRestaurantScreen(
            restaurantId: restaurantId,
            email: email,
          ),
        ),
      );
    } else if (index == 1) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (context) => RestaurantPostScreen(
            restaurantId: restaurantId,
            email: email,
          ),
        ),
      );
    } else if (index == 2) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (context) => ChatRestaurantScreen(
            restaurantId: restaurantId,
            email: email,
          ),
        ),
      );
    } else if (index == 3) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (context) => OderRestaurantScreen(
            restaurantId: restaurantId,
            email: email,
          ),
        ),
      );
    } else if (index == 4) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (context) => SettingsRestaurantScreen(
            restaurantId: restaurantId,
            email: email,
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.white,
            Colors.grey[50]!,
          ],
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 10,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: BottomNavigationBar(
        type: BottomNavigationBarType.fixed,
        currentIndex: currentIndex,
        selectedItemColor: Colors.deepOrange,
        unselectedItemColor: const Color.fromARGB(255, 42, 40, 40),
        backgroundColor: const Color.fromARGB(0, 0, 0, 0),
        elevation: 0,
        selectedLabelStyle: const TextStyle(
          fontWeight: FontWeight.bold,
          fontSize: 12,
        ),
        unselectedLabelStyle: const TextStyle(
          fontSize: 11,
        ),
        items: [
          BottomNavigationBarItem(
            icon: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: currentIndex == 0
                    ? Colors.deepOrange.withOpacity(0.1)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                Icons.home_rounded,
                size: currentIndex == 0 ? 28 : 24,
              ),
            ),
            label: 'หน้าแรก',
          ),
          BottomNavigationBarItem(
            icon: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: currentIndex == 1
                    ? Colors.deepOrange.withOpacity(0.1)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                Icons.restaurant_menu_rounded,
                size: currentIndex == 1 ? 28 : 24,
              ),
            ),
            label: 'รายการ',
          ),
          BottomNavigationBarItem(
            icon: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: currentIndex == 2
                    ? Colors.deepOrange.withOpacity(0.1)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                Icons.chat_bubble_rounded,
                size: currentIndex == 2 ? 28 : 24,
              ),
            ),
            label: 'แชท',
          ),
          BottomNavigationBarItem(
            icon: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: currentIndex == 3
                    ? Colors.deepOrange.withOpacity(0.1)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                Icons.task_alt_rounded,
                size: currentIndex == 3 ? 28 : 24,
              ),
            ),
            label: 'ยืนยันคำสั่งซื้อ',
          ),
          BottomNavigationBarItem(
            icon: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: currentIndex == 4
                    ? Colors.deepOrange.withOpacity(0.1)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                Icons.person_rounded,
                size: currentIndex == 4 ? 28 : 24,
              ),
            ),
            label: 'โปรไฟล์',
          ),
        ],
        onTap: (index) => _onTap(context, index),
      ),
    );
  }
}
