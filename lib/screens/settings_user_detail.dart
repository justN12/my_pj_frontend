import 'dart:io';
import 'dart:convert';
import '../config/api_config.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

class SettingsUserDetailScreen extends StatefulWidget {
  final String userId;
  const SettingsUserDetailScreen({Key? key, required this.userId})
      : super(key: key);

  @override
  State<SettingsUserDetailScreen> createState() =>
      _SettingsUserDetailScreenState();
}

class _SettingsUserDetailScreenState extends State<SettingsUserDetailScreen> {
  Map<String, dynamic> userData = {};
  bool isLoading = true;
  bool isSaving = false;
  String? errorMsg;

  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _surnameController = TextEditingController(); // เพิ่ม controller
  final _addressController = TextEditingController();
  final _phoneController = TextEditingController();
  final _latitudeController = TextEditingController();
  final _longitudeController = TextEditingController();

  String _genderValue = 'ชาย';
  final _genderOtherController = TextEditingController();
  double? _latitude;
  double? _longitude;
  String? _imgUrl;
  XFile? _pickedImage;

  @override
  void initState() {
    super.initState();
    _fetchUser();
  }

  Future<void> _fetchUser() async {
    final url = Uri.parse('${ApiConfig.baseUrl}/getUser.php');
    final response = await http.post(url, body: {'user_id': widget.userId});
    if (response.statusCode == 200) {
      final data = json.decode(response.body);
      if (data is List && data.isNotEmpty) {
        userData = data[0];
        _nameController.text = userData['user_name'] ?? '';
        _surnameController.text = userData['user_surname'] ?? ''; // รับค่า
        _addressController.text = userData['address'] ?? '';
        _phoneController.text = userData['phone'] ?? '';
        _latitudeController.text = userData['latitude']?.toString() ?? '';
        _longitudeController.text = userData['longitude']?.toString() ?? '';
        // Gender logic
        String gender = userData['gender'] ?? '';
        if (gender == 'ชาย' || gender == 'หญิง') {
          _genderValue = gender;
          _genderOtherController.text = '';
        } else if (gender.isNotEmpty) {
          _genderValue = 'อื่นๆ';
          _genderOtherController.text = gender;
        }
        // LatLng
        _latitude = double.tryParse(_latitudeController.text) ?? null;
        _longitude = double.tryParse(_longitudeController.text) ?? null;
      }
    }
    setState(() {
      isLoading = false;
    });
  }

  Future<void> _pickLocation() async {
    LatLng initial = LatLng(
      _latitude ?? 19.98586940,
      _longitude ?? 99.84446340,
    );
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
        _latitudeController.text = _latitude!.toStringAsFixed(8);
        _longitudeController.text = _longitude!.toStringAsFixed(8);
      });
    }
  }

  Future<void> _pickProfileImage() async {
    final picker = ImagePicker();
    final img =
        await picker.pickImage(source: ImageSource.gallery, imageQuality: 80);
    if (img != null) {
      setState(() {
        _pickedImage = img;
        _imgUrl = img.path;
      });
    }
  }

  Future<String?> _uploadProfileImage() async {
    if (_pickedImage == null) return null;
    // ตัวอย่างการอัปโหลดไฟล์ (API ต้องรองรับ)
    final url = Uri.parse('${ApiConfig.baseUrl}/upload_user_img.php');
    var request = http.MultipartRequest('POST', url);
    request.files
        .add(await http.MultipartFile.fromPath('file', _pickedImage!.path));
    request.fields['user_id'] = widget.userId;
    final response = await request.send();
    if (response.statusCode == 200) {
      final respStr = await response.stream.bytesToString();
      final respJson = json.decode(respStr);
      return respJson['img_path']; // สมมติ backend ส่ง path กลับมา
    }
    return null;
  }

  Future<void> _saveUser() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      isSaving = true;
      errorMsg = null;
    });
    String gender =
        _genderValue == 'อื่นๆ' ? _genderOtherController.text : _genderValue;

    final url = Uri.parse('${ApiConfig.baseUrl}/setting_user.php');
    bool success = false;

    if (_pickedImage != null) {
      // ส่งแบบ multipart/form-data ถ้ามีรูปใหม่
      var request = http.MultipartRequest('POST', url);
      request.fields['user_id'] = widget.userId;
      request.fields['user_name'] = _nameController.text;
      request.fields['user_surname'] = _surnameController.text; // ส่งค่า
      request.fields['gender'] = gender;
      request.fields['address'] = _addressController.text;
      request.fields['phone'] = _phoneController.text;
      request.fields['latitude'] = _latitudeController.text;
      request.fields['longitude'] = _longitudeController.text;
      request.files.add(
          await http.MultipartFile.fromPath('user_img', _pickedImage!.path));
      var response = await request.send();
      if (response.statusCode == 200) {
        success = true;
      } else {
        errorMsg = 'เกิดข้อผิดพลาด (${response.statusCode})';
      }
    } else {
      // ส่ง path เดิม (img_user/...) ไม่ต้องส่ง URL เต็ม
      String imgPath = '';
      if (_imgUrl != null && _imgUrl!.contains('img_user/')) {
        // ถ้าเป็น path img_user/... ให้ใช้ path นั้น
        imgPath = _imgUrl!.substring(_imgUrl!.indexOf('img_user/'));
      } else if (_imgUrl != null && !_imgUrl!.startsWith('http')) {
        // ถ้าเป็นไฟล์ในเครื่อง ให้ใช้ path ตรงๆ
        imgPath = _imgUrl!;
      } else {
        imgPath = '';
      }
      final body = {
        'user_id': widget.userId,
        'user_name': _nameController.text,
        'user_surname': _surnameController.text, // ส่งค่า
        'gender': gender,
        'address': _addressController.text,
        'phone': _phoneController.text,
        'latitude': _latitudeController.text,
        'longitude': _longitudeController.text,
        'user_img': imgPath,
      };
      final response = await http.post(url, body: body);
      if (response.statusCode == 200) {
        success = true;
      } else {
        errorMsg = 'เกิดข้อผิดพลาด (${response.statusCode})';
      }
    }

    setState(() => isSaving = false);
    if (success) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content:
              Text('บันทึกข้อมูลสำเร็จ', style: TextStyle(color: Colors.white)),
          backgroundColor: Colors.green));
      Navigator.pop(context, true);
    } else if (errorMsg != null) {
      setState(() {});
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(errorMsg!, style: TextStyle(color: Colors.white)),
          backgroundColor: Colors.red));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return Scaffold(
        backgroundColor: const Color(0xFFF8F6F2),
        appBar: AppBar(
          backgroundColor: Colors.white,
          elevation: 0.5,
          title: const Text('ข้อมูลผู้ใช้',
              style:
                  TextStyle(fontWeight: FontWeight.bold, color: Colors.black)),
          iconTheme: const IconThemeData(color: Colors.black),
        ),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    final imgUrl = userData['user_img'] != null &&
            userData['user_img'].toString().isNotEmpty
        ? (userData['user_img'].toString().startsWith('http')
            ? userData['user_img']
            : ApiConfig.baseUrl + '/' + userData['user_img'])
        : '';
    _imgUrl = imgUrl.isNotEmpty ? imgUrl : null;

    return Scaffold(
      backgroundColor: const Color(0xFFF8F6F2),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0.5,
        title: const Text('รายละเอียดผู้ใช้',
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
                          : (_imgUrl != null ? NetworkImage(_imgUrl!) : null)
                              as ImageProvider?,
                      backgroundColor: Colors.grey[200],
                      child: (_imgUrl == null && _pickedImage == null)
                          ? Icon(Icons.person,
                              color: Colors.orange[300], size: 60)
                          : null,
                    ),
                  ),
                  Positioned(
                    right: MediaQuery.of(context).size.width / 2 - 60,
                    bottom: 0,
                    child: GestureDetector(
                      onTap: _pickProfileImage,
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
                      controller: _nameController,
                      decoration: InputDecoration(
                        labelText: 'ชื่อผู้ใช้',
                        prefixIcon: Icon(Icons.person, color: Colors.orange),
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                      validator: (v) =>
                          v == null || v.isEmpty ? 'กรุณากรอกชื่อ' : null,
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _surnameController,
                      decoration: InputDecoration(
                        labelText: 'นามสกุล',
                        prefixIcon:
                            Icon(Icons.person_outline, color: Colors.orange),
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                      validator: (v) =>
                          v == null || v.isEmpty ? 'กรุณากรอกนามสกุล' : null,
                    ),
                    const SizedBox(height: 14),
                    // Gender dropdown
                    Row(
                      children: [
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            value: _genderValue,
                            decoration: InputDecoration(
                              labelText: 'เพศ',
                              prefixIcon: Icon(Icons.wc, color: Colors.orange),
                              border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12)),
                            ),
                            items: [
                              DropdownMenuItem(
                                  value: 'ชาย', child: Text('ชาย')),
                              DropdownMenuItem(
                                  value: 'หญิง', child: Text('หญิง')),
                              DropdownMenuItem(
                                  value: 'อื่นๆ', child: Text('อื่นๆ')),
                            ],
                            onChanged: (val) {
                              setState(() {
                                _genderValue = val ?? 'ชาย';
                                if (_genderValue != 'อื่นๆ') {
                                  _genderOtherController.text = '';
                                }
                              });
                            },
                          ),
                        ),
                        if (_genderValue == 'อื่นๆ') ...[
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextFormField(
                              controller: _genderOtherController,
                              decoration: InputDecoration(
                                labelText: 'ระบุเพศ',
                                border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12)),
                              ),
                              validator: (v) {
                                if (_genderValue == 'อื่นๆ' &&
                                    (v == null || v.isEmpty)) {
                                  return 'กรุณาระบุเพศ';
                                }
                                return null;
                              },
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              // Card: ที่อยู่ เบอร์ พิกัด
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
                      controller: _addressController,
                      decoration: InputDecoration(
                        labelText: 'ที่อยู่',
                        prefixIcon:
                            Icon(Icons.location_on, color: Colors.orange),
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _phoneController,
                      decoration: InputDecoration(
                        labelText: 'เบอร์โทร',
                        prefixIcon: Icon(Icons.phone, color: Colors.orange),
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                      keyboardType: TextInputType.phone,
                    ),
                    const SizedBox(height: 14),
                    // ปุ่มเลือกพิกัดแบบ Container ตามภาพ
                    Container(
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: Colors.orange[50],
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.orange, width: 1),
                      ),
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(8),
                          onTap: _pickLocation,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                                vertical: 12, horizontal: 8),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.map, color: Colors.orange),
                                const SizedBox(width: 8),
                                Text(
                                  'เลือกพิกัด',
                                  style: TextStyle(
                                    color: Colors.orange,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (_latitude != null && _longitude != null) ...[
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Icon(Icons.location_pin,
                              color: Colors.orange, size: 18),
                          Text(
                            ' (${_latitude?.toStringAsFixed(5)}, ${_longitude?.toStringAsFixed(5)})',
                            style: TextStyle(
                                fontSize: 13, color: Colors.grey[700]),
                          ),
                        ],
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
                                markerId: MarkerId('user'),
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
              if (errorMsg != null)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  child: Text(errorMsg!, style: TextStyle(color: Colors.red)),
                ),
              // ปุ่มบันทึก
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
                child: SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    icon: isSaving
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(
                                color: Colors.white, strokeWidth: 2))
                        : const Icon(Icons.save, color: Colors.white),
                    onPressed: isSaving ? null : _saveUser,
                    label: Text(
                      isSaving ? 'กำลังบันทึก...' : 'บันทึก',
                      style: const TextStyle(
                          fontSize: 18, fontWeight: FontWeight.bold),
                    ),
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
        title: const Text('เลือกพิกัดที่อยู่',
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
        markers: {
          Marker(
              markerId: MarkerId('user'),
              position: _selected!,
              icon: BitmapDescriptor.defaultMarkerWithHue(
                  BitmapDescriptor.hueOrange))
        },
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
