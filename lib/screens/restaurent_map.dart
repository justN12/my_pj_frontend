import 'dart:convert';
import 'oder_user_screen.dart';
import '../config/api_config.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

class RestaurentMapScreen extends StatefulWidget {
  final Map<String, dynamic> restaurant;
  final String userId;
  final String email;
  final Map<String, dynamic> order;

  const RestaurentMapScreen({
    Key? key,
    required this.restaurant,
    required this.userId,
    required this.email,
    required this.order,
  }) : super(key: key);

  @override
  State<RestaurentMapScreen> createState() => _RestaurentMapScreenState();
}

class _RestaurentMapScreenState extends State<RestaurentMapScreen> {
  GoogleMapController? _mapController;

  @override
  Widget build(BuildContext context) {
    final lat = double.tryParse(widget.restaurant['latitude'].toString()) ??
        19.98586940;
    final lng = double.tryParse(widget.restaurant['longitude'].toString()) ??
        99.84446340;
    final shopName = widget.restaurant['restaurants_name'] ?? '';
    final address = widget.restaurant['address'] ?? '';

    return Scaffold(
      appBar: AppBar(
        title: Text('นำทางไปยังร้านอาหาร'),
        backgroundColor: Colors.orange,
        foregroundColor: Colors.white,
      ),
      body: Column(
        children: [
          Expanded(
            child: GoogleMap(
              initialCameraPosition: CameraPosition(
                target: LatLng(lat, lng),
                zoom: 16,
              ),
              markers: {
                Marker(
                  markerId: MarkerId('restaurant'),
                  position: LatLng(lat, lng),
                  infoWindow: InfoWindow(title: shopName, snippet: address),
                  icon: BitmapDescriptor.defaultMarkerWithHue(
                      BitmapDescriptor.hueOrange),
                ),
              },
              onMapCreated: (controller) => _mapController = controller,
              myLocationEnabled: true,
              zoomControlsEnabled: false,
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                Text(
                  shopName,
                  style: const TextStyle(
                      fontSize: 20, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                Text(
                  address,
                  style: const TextStyle(fontSize: 16, color: Colors.grey),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: () async {
                      final lat = double.tryParse(
                              widget.restaurant['latitude'].toString()) ??
                          19.98586940;
                      final lng = double.tryParse(
                              widget.restaurant['longitude'].toString()) ??
                          99.84446340;
                      final googleMapsUrl =
                          'https://www.google.com/maps/search/?api=1&query=$lat,$lng';
                      if (await canLaunchUrl(Uri.parse(googleMapsUrl))) {
                        await launchUrl(Uri.parse(googleMapsUrl),
                            mode: LaunchMode.externalApplication);
                      } else {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('ไม่สามารถเปิด Google Maps ได้'),
                            backgroundColor: Colors.red,
                          ),
                        );
                      }
                    },
                    label: const Text('เปิดนำทางไปยังร้าน',
                        style: TextStyle(
                            fontSize: 18, fontWeight: FontWeight.bold)),
                    icon: const Icon(Icons.navigation, color: Colors.white),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green,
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
        ],
      ),
    );
  }
}
