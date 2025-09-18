import '../screens/home_screen.dart';
import '../screens/chat_screen.dart';
import 'package:flutter/material.dart';
import '../screens/explore_screen.dart';
import '../screens/oder_user_screen.dart'; // เพิ่มบรรทัดนี้
import '../screens/settings_screen.dart'; // เพิ่ม import สำหรับหน้าคำสั่งซื้อ

class UserNavbar extends StatelessWidget {
  final String userId;
  final String email;
  final int currentIndex;

  const UserNavbar({
    super.key,
    required this.userId,
    required this.email,
    required this.currentIndex,
  });

  void _onTabTapped(BuildContext context, int index) {
    if (index == currentIndex) return; // Don't navigate to same page

    Widget destination;
    switch (index) {
      case 0:
        destination = HomeScreen(userId: userId, email: email);
        break;
      case 1:
        destination = ExploreScreen(userId: userId, email: email);
        break;
      case 2:
        destination = ChatScreen(userId: userId, email: email);
        break;
      case 3:
        destination = OderUserScreen(
            userId: userId, email: email);
        break;
      case 4:
        destination = SettingsScreen(userId: userId, email: email);
        break;
      default:
        return;
    }

    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (context) => destination),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.08),
            spreadRadius: 0,
            blurRadius: 20,
            offset: const Offset(0, -8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        child: BottomNavigationBar(
          type: BottomNavigationBarType.fixed,
          currentIndex: currentIndex,
          selectedItemColor: const Color(0xFFFF6B6B),
          unselectedItemColor: const Color.fromARGB(255, 0, 0, 0),
          showSelectedLabels: true,
          showUnselectedLabels: true,
          selectedLabelStyle: const TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 12,
          ),
          unselectedLabelStyle: const TextStyle(
            fontWeight: FontWeight.w500,
            fontSize: 12,
          ),
          backgroundColor: Colors.transparent,
          elevation: 0,
          iconSize: 26,
          onTap: (index) => _onTabTapped(context, index),
          items: const [
            BottomNavigationBarItem(
              icon: Icon(Icons.home_rounded),
              label: 'หน้าหลัก',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.restaurant_menu_outlined),
              label: 'อาหาร',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.chat_bubble_outline_rounded),
              label: 'แชท',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.receipt_long_rounded),
              label: 'คำสั่งซื้อ',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.person_outline_rounded),
              label: 'โปรไฟล์',
            ),
          ],
        ),
      ),
    );
  }
}
