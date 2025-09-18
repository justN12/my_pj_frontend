import 'dart:convert';
import '../config/api_config.dart';
import 'dart:io'; // สำหรับ FileImage
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

class SettingsRestaurantDetailScreen extends StatefulWidget {
  final String restaurantId;
  const SettingsRestaurantDetailScreen({Key? key, required this.restaurantId})
      : super(key: key);

  @override
  State<SettingsRestaurantDetailScreen> createState() =>
      _SettingsRestaurantDetailScreenState();
}

class _SettingsRestaurantDetailScreenState
    extends State<SettingsRestaurantDetailScreen> {
  Map<String, dynamic>? _restaurant;
  bool _isLoading = true;
  bool _isSaving = false;
  String? _error;
  final _formKey = GlobalKey<FormState>();

  // Editable fields
  TextEditingController _nameCtrl = TextEditingController();
  TextEditingController _ownerCtrl = TextEditingController();
  TextEditingController _addressCtrl = TextEditingController();
  TextEditingController _phoneCtrl = TextEditingController();
  TimeOfDay? _openTime;
  TimeOfDay? _closeTime;
  double? _latitude;
  double? _longitude;
  String? _imageUrl;
  XFile? _pickedImage;

  @override
  void initState() {
    super.initState();
    _fetchRestaurant();
  }

  Future<void> _fetchRestaurant() async {
    setState(() {
      _isLoading = true;
    });
    final url = Uri.parse('${ApiConfig.baseUrl}${ApiConfig.getRestaurants}');
    final resp = await http.post(url,
        headers: {'Content-Type': 'application/x-www-form-urlencoded'},
        body: {'restaurants_id': widget.restaurantId});
    if (resp.statusCode == 200) {
      final data = jsonDecode(resp.body);
      if (data is List && data.isNotEmpty) {
        final r = data[0];
        _restaurant = r;
        _nameCtrl.text = r['restaurants_name'] ?? '';
        _ownerCtrl.text = r['shop_owner'] ?? '';
        _addressCtrl.text = r['address'] ?? '';
        _phoneCtrl.text = r['phone'] ?? '';
        _openTime = _parseTime(r['open']);
        _closeTime = _parseTime(r['close']);
        _latitude =
            double.tryParse(r['latitude']?.toString() ?? '') ?? 19.98586940;
        _longitude =
            double.tryParse(r['longitude']?.toString() ?? '') ?? 99.84446340;
        _imageUrl =
            r['image_url'] != null && r['image_url'].toString().isNotEmpty
                ? '${ApiConfig.baseUrl}${r['image_url']}'
                : null;
      }
    }
    setState(() {
      _isLoading = false;
    });
  }

  TimeOfDay? _parseTime(dynamic t) {
    if (t == null) return null;
    final parts = t.toString().split(':');
    if (parts.length >= 2) {
      return TimeOfDay(
          hour: int.tryParse(parts[0]) ?? 0,
          minute: int.tryParse(parts[1]) ?? 0);
    }
    return null;
  }

  Future<void> _pickImage() async {
    final picker = ImagePicker();
    final img =
        await picker.pickImage(source: ImageSource.gallery, imageQuality: 80);
    if (img != null) {
      setState(() {
        _pickedImage = img;
        _imageUrl = img.path;
      });
    }
  }

  Future<void> _pickLocation() async {
    LatLng initial =
        LatLng(_latitude ?? 19.98586940, _longitude ?? 99.84446340);
    final LatLng? picked = await Navigator.push<LatLng>(
      context,
      MaterialPageRoute(
        builder: (context) => _MapPickerScreen(initialLocation: initial),
      ),
    );
    if (picked != null) {
      setState(() {
        _latitude = picked.latitude;
        _longitude = picked.longitude;
      });
    }
  }

  Future<void> _pickTime(bool isOpen) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: isOpen
          ? (_openTime ?? TimeOfDay(hour: 9, minute: 0))
          : (_closeTime ?? TimeOfDay(hour: 22, minute: 0)),
    );
    if (picked != null) {
      setState(() {
        if (isOpen)
          _openTime = picked;
        else
          _closeTime = picked;
      });
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _isSaving = true;
      _error = null;
    });

    final url = Uri.parse('${ApiConfig.baseUrl}setting_restaurant.php');
    bool success = false;

    if (_pickedImage != null) {
      // ส่งแบบ multipart/form-data ถ้ามีรูปใหม่
      var request = http.MultipartRequest('POST', url);
      request.fields['restaurants_id'] = widget.restaurantId;
      request.fields['restaurants_name'] = _nameCtrl.text;
      request.fields['shop_owner'] = _ownerCtrl.text;
      request.fields['address'] = _addressCtrl.text;
      request.fields['phone'] = _phoneCtrl.text;
      request.fields['open'] =
          "${_openTime?.hour.toString().padLeft(2, '0')}:${_openTime?.minute.toString().padLeft(2, '0')}:00";
      request.fields['close'] =
          "${_closeTime?.hour.toString().padLeft(2, '0')}:${_closeTime?.minute.toString().padLeft(2, '0')}:00";
      request.fields['latitude'] = _latitude?.toString() ?? '';
      request.fields['longitude'] = _longitude?.toString() ?? '';
      request.files.add(
        await http.MultipartFile.fromPath('image_url', _pickedImage!.path),
      );
      var response = await request.send();
      if (response.statusCode == 200) {
        success = true;
      } else {
        _error = 'บันทึกไม่สำเร็จ (${response.statusCode})';
      }
    } else {
      // ส่งข้อมูลแบบ JSON ถ้าไม่ได้เลือกไฟล์ใหม่
      final body = {
        "restaurants_id": widget.restaurantId,
        "restaurants_name": _nameCtrl.text,
        "shop_owner": _ownerCtrl.text,
        "address": _addressCtrl.text,
        "phone": _phoneCtrl.text,
        "open":
            "${_openTime?.hour.toString().padLeft(2, '0')}:${_openTime?.minute.toString().padLeft(2, '0')}:00",
        "close":
            "${_closeTime?.hour.toString().padLeft(2, '0')}:${_closeTime?.minute.toString().padLeft(2, '0')}:00",
        "latitude": _latitude?.toString() ?? '',
        "longitude": _longitude?.toString() ?? '',
        "image_url": _imageUrl != null && _imageUrl!.contains('img_restaurant/')
            ? _imageUrl!.substring(_imageUrl!.indexOf('img_restaurant/'))
            : '',
      };
      final resp = await http.post(url,
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode(body));
      if (resp.statusCode == 200) {
        success = true;
      } else {
        _error = 'บันทึกไม่สำเร็จ (${resp.statusCode})';
      }
    }

    setState(() {
      _isSaving = false;
    });
    if (success) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('อัพเดตข้อมูลเรียบร้อยแล้ว'),
          backgroundColor: Colors.green,
        ),
      );
      Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading)
      return const Scaffold(
          backgroundColor: Color(0xFFF8F6F2),
          body: Center(child: CircularProgressIndicator()));
    if (_restaurant == null)
      return Scaffold(
          backgroundColor: Color(0xFFF8F6F2),
          body: Center(child: Text('ไม่พบข้อมูลร้านอาหาร')));

    return Scaffold(
      backgroundColor: const Color(0xFFF8F6F2),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0.5,
        title: const Text('รายละเอียดร้านอาหาร',
            style: TextStyle(fontWeight: FontWeight.bold, color: Colors.black)),
        iconTheme: const IconThemeData(color: Colors.black),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 0, vertical: 0),
        child: Form(
          key: _formKey,
          child: Column(
            children: [
              const SizedBox(height: 18),
              // รูปโปรไฟล์ + edit icon
              Stack(
                alignment: Alignment.bottomRight,
                children: [
                  Center(
                    child: CircleAvatar(
                      radius: 60,
                      backgroundImage: _pickedImage != null
                          ? FileImage(File(_pickedImage!.path))
                          : (_imageUrl != null
                              ? NetworkImage(_imageUrl!)
                              : null) as ImageProvider?,
                      backgroundColor: Colors.grey[200],
                      child: (_imageUrl == null && _pickedImage == null)
                          ? Icon(Icons.store, color: Colors.grey[400], size: 60)
                          : null,
                    ),
                  ),
                  Positioned(
                    right: MediaQuery.of(context).size.width / 2 - 60,
                    bottom: 0,
                    child: GestureDetector(
                      onTap: _pickImage,
                      child: Container(
                        decoration: BoxDecoration(
                          color: Colors.orange,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(color: Colors.black12, blurRadius: 4)
                          ],
                        ),
                        padding: const EdgeInsets.all(8),
                        child: const Icon(Icons.edit,
                            color: Colors.white, size: 22),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              // Card: ข้อมูลทั่วไป
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                padding:
                    const EdgeInsets.symmetric(vertical: 18, horizontal: 18),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  boxShadow: [
                    BoxShadow(
                        color: Colors.black.withOpacity(0.06),
                        blurRadius: 12,
                        offset: Offset(0, 4))
                  ],
                ),
                child: Column(
                  children: [
                    TextFormField(
                      controller: _nameCtrl,
                      decoration: InputDecoration(
                        labelText: 'ชื่อร้านอาหาร',
                        prefixIcon: Icon(Icons.store, color: Colors.orange),
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                      validator: (v) =>
                          v == null || v.isEmpty ? 'กรุณากรอกชื่อร้าน' : null,
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _ownerCtrl,
                      decoration: InputDecoration(
                        labelText: 'ชื่อเจ้าของร้านอาหาร',
                        prefixIcon: Icon(Icons.person, color: Colors.orange),
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                      validator: (v) => v == null || v.isEmpty
                          ? 'กรุณากรอกชื่อเจ้าของ'
                          : null,
                    ),
                  ],
                ),
              ),
              // Card: ที่อยู่และเบอร์ + เวลาเปิด/ปิด + เลือกพิกัด
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                padding:
                    const EdgeInsets.symmetric(vertical: 18, horizontal: 18),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  boxShadow: [
                    BoxShadow(
                        color: Colors.black.withOpacity(0.06),
                        blurRadius: 12,
                        offset: Offset(0, 4))
                  ],
                ),
                child: Column(
                  children: [
                    TextFormField(
                      controller: _addressCtrl,
                      decoration: InputDecoration(
                        labelText: 'ที่อยู่',
                        prefixIcon:
                            Icon(Icons.location_on, color: Colors.orange),
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                      validator: (v) =>
                          v == null || v.isEmpty ? 'กรุณากรอกที่อยู่' : null,
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _phoneCtrl,
                      decoration: InputDecoration(
                        labelText: 'เบอร์มือถือ',
                        prefixIcon: Icon(Icons.phone, color: Colors.orange),
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                      keyboardType: TextInputType.phone,
                      validator: (v) =>
                          v == null || v.isEmpty ? 'กรุณากรอกเบอร์' : null,
                    ),
                    const SizedBox(height: 14),
                    // --- เวลาเปิด/ปิดร้าน ---
                    TextFormField(
                      readOnly: true,
                      decoration: InputDecoration(
                        labelText: 'เวลาเปิดร้าน',
                        prefixIcon:
                            Icon(Icons.access_time, color: Colors.orange),
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                      controller: TextEditingController(
                        text: _openTime != null
                            ? '${_openTime!.hour.toString().padLeft(2, '0')}:${_openTime!.minute.toString().padLeft(2, '0')}'
                            : '',
                      ),
                      onTap: () => _pickTime(true),
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      readOnly: true,
                      decoration: InputDecoration(
                        labelText: 'เวลาปิดร้าน',
                        prefixIcon:
                            Icon(Icons.access_time, color: Colors.orange),
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                      controller: TextEditingController(
                        text: _closeTime != null
                            ? '${_closeTime!.hour.toString().padLeft(2, '0')}:${_closeTime!.minute.toString().padLeft(2, '0')}'
                            : '',
                      ),
                      onTap: () => _pickTime(false),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        icon: const Icon(Icons.map, color: Colors.orange),
                        label: const Text('เลือกพิกัด',
                            style: TextStyle(
                                color: Colors.orange,
                                fontWeight: FontWeight.bold)),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.orange[50],
                          foregroundColor: Colors.orange,
                          elevation: 0,
                          side:
                              const BorderSide(color: Colors.orange, width: 1),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8)),
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          textStyle:
                              const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        onPressed: _pickLocation,
                      ),
                    ),
                    if (_latitude != null && _longitude != null) ...[
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Row(
                          children: [
                            Icon(Icons.location_pin,
                                color: Colors.orange, size: 18),
                            Text(
                                ' (${_latitude?.toStringAsFixed(5)}, ${_longitude?.toStringAsFixed(5)})',
                                style: TextStyle(
                                    fontSize: 13, color: Colors.grey[700])),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        height: 180,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(12),
                          color: Colors.grey[100],
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: GoogleMap(
                            initialCameraPosition: CameraPosition(
                              target: LatLng(_latitude!, _longitude!),
                              zoom: 16,
                            ),
                            markers: {
                              Marker(
                                markerId: MarkerId('shop'),
                                position: LatLng(_latitude!, _longitude!),
                                icon: BitmapDescriptor.defaultMarkerWithHue(
                                    BitmapDescriptor.hueOrange),
                              ),
                            },
                            zoomControlsEnabled: false,
                            myLocationEnabled: false,
                            myLocationButtonEnabled: false,
                            onMapCreated: (_) {},
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 18),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  child: Text(_error!, style: TextStyle(color: Colors.red)),
                ),
              // ปุ่มบันทึก
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
                child: SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    icon: const Icon(Icons.save, color: Colors.white),
                    onPressed: _isSaving ? null : _save,
                    label: _isSaving
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(
                                color: Colors.white, strokeWidth: 2))
                        : const Text('บันทึก',
                            style: TextStyle(
                                fontSize: 18, fontWeight: FontWeight.bold)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.orange,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14)),
                      elevation: 4,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}

// --- เพิ่มหน้าสำหรับเลือกพิกัดแบบเต็มจอ ---
class _MapPickerScreen extends StatefulWidget {
  final LatLng initialLocation;
  const _MapPickerScreen({required this.initialLocation});

  @override
  State<_MapPickerScreen> createState() => _MapPickerScreenState();
}

class _MapPickerScreenState extends State<_MapPickerScreen> {
  LatLng? _selected;
  GoogleMapController? _controller;

  @override
  void initState() {
    super.initState();
    _selected = widget.initialLocation;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('เลือกพิกัดร้านอาหาร',
            style: TextStyle(color: Colors.black)),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 0.5,
        actions: [
          TextButton(
            onPressed: () {
              if (_selected != null) {
                Navigator.of(context).pop(_selected);
              }
            },
            child: const Text('บันทึก',
                style: TextStyle(
                    color: Colors.orange, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
      body: GoogleMap(
        initialCameraPosition: CameraPosition(target: _selected!, zoom: 15),
        markers: {Marker(markerId: MarkerId('shop'), position: _selected!)},
        onTap: (latLng) {
          setState(() {
            _selected = latLng;
          });
        },
        onMapCreated: (controller) => _controller = controller,
        myLocationEnabled: true,
        zoomControlsEnabled: true,
      ),
    );
  }
}
