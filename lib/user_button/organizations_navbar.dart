import 'package:flutter/material.dart';
import '../screens/home_organization.dart';
import '../screens/organization_food.dart';
import '../screens/chat_organization.dart';
import '../screens/oder_organization.dart';
import '../screens/settings_organization.dart';

class OrganizationsNavbar extends StatelessWidget {
  final String organizationsId;
  final String email;
  final int currentIndex;

  const OrganizationsNavbar({
    Key? key,
    required this.organizationsId,
    required this.email,
    required this.currentIndex,
  }) : super(key: key);

  void _onTabTapped(BuildContext context, int index) {
    if (index == currentIndex) return;
    Widget destination;
    switch (index) {
      case 0:
        destination = HomeOrganizationScreen(
          organizationId: organizationsId,
          email: email,
        );
        break;
      case 1:
        destination = OrganizationFoodScreen(
          organizationId: organizationsId,
          email: email,
        );
        break;
      case 2:
        destination = OrganizationChatScreen(
          organizationId: organizationsId,
          email: email,
        );
        break;
      case 3:
        destination = OderOrganizationScreen(
          organizationId: organizationsId,
          email: email,
        );
        break;
      case 4:
        destination = SettingsOrganizationScreen(
          organizationId: organizationsId,
          email: email,
        );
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
              label: 'หน้าแรก',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.restaurant),
              label: 'อาหาร',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.chat_bubble_outline_rounded),
              label: 'แชท',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.list_alt),
              label: 'คำขอรับบริจาค',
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
