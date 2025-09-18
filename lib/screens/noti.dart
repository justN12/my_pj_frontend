import 'package:flutter/material.dart';

class NotiScreen extends StatelessWidget {
  const NotiScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final List<NotificationItem> notifications = [
      NotificationItem(
        id: '1',
        storeName: 'Chill Chill',
        message: 'คำสั่งซื้อของคุณได้รับการยืนยันแล้ว',
        timestamp: '3 นาทีที่แล้ว',
        avatarColor: Colors.brown,
        isRead: false,
      ),
      NotificationItem(
        id: '2',
        storeName: 'BanMom',
        message: 'คำขอของคุณได้รับการยืนยันแล้ว',
        timestamp: '5 นาทีที่แล้ว',
        avatarColor: Colors.orange,
        isRead: false,
      ),
    ];

    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios, color: Colors.black),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'แจ้งเตือน',
          style: TextStyle(
            color: Colors.black,
            fontSize: 18,
            fontWeight: FontWeight.w600,
          ),
        ),
        centerTitle: false,
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Section Header
          Container(
            color: Colors.white,
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            child: const Text(
              'ใหม่',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: Colors.black87,
              ),
            ),
          ),
          // Notifications List
          Expanded(
            child: Container(
              color: Colors.white,
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: notifications.length,
                separatorBuilder: (context, index) => Divider(
                  color: Colors.grey[200],
                  thickness: 1,
                  height: 1,
                ),
                itemBuilder: (context, index) {
                  return _buildNotificationItem(notifications[index]);
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNotificationItem(NotificationItem notification) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Avatar
          CircleAvatar(
            radius: 25,
            backgroundColor: notification.avatarColor,
            child: const Icon(
              Icons.restaurant,
              color: Colors.white,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          // Content
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Store Name
                Text(
                  notification.storeName,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: Colors.black87,
                  ),
                ),
                const SizedBox(height: 4),
                // Message
                Text(
                  notification.message,
                  style: TextStyle(
                    fontSize: 14,
                    color: Colors.grey[700],
                  ),
                ),
                const SizedBox(height: 4),
                // Timestamp
                Text(
                  notification.timestamp,
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey[500],
                  ),
                ),
              ],
            ),
          ),
          // Document Icon
          Container(
            padding: const EdgeInsets.all(8),
            child: Icon(
              Icons.description_outlined,
              color: Colors.grey[400],
              size: 24,
            ),
          ),
        ],
      ),
    );
  }
}

class NotificationItem {
  final String id;
  final String storeName;
  final String message;
  final String timestamp;
  final Color avatarColor;
  final bool isRead;

  NotificationItem({
    required this.id,
    required this.storeName,
    required this.message,
    required this.timestamp,
    required this.avatarColor,
    this.isRead = false,
  });
}
