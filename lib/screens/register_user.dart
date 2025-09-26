import 'dart:convert';
import 'map_picker.dart';
import 'dart:typed_data';
import '../config/api_config.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:awesome_dialog/awesome_dialog.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _usernameController = TextEditingController();
  final _usersurnameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _birthdayController = TextEditingController();
  final _genderController = TextEditingController();
  final _addressController = TextEditingController();
  final _phoneController = TextEditingController();
  final _ageController = TextEditingController();
  final _latitudeController = TextEditingController();
  final _longitudeController = TextEditingController();

  Uint8List? _imageBytes;
  String? _imageFileName;
  bool _obscurePassword = true;

  @override
  void initState() {
    super.initState();
  }

  Future<void> _selectDate(BuildContext context) async {
    DateTime? picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime(1900),
      lastDate: DateTime.now(),
      builder: (context, child) {
        return Theme(
          data: ThemeData.light().copyWith(
            colorScheme: const ColorScheme.light(
              primary: Color(0xFFFF6F42),
              onPrimary: Colors.white,
              onSurface: Colors.black,
            ),
            textButtonTheme: TextButtonThemeData(
              style: TextButton.styleFrom(
                foregroundColor: const Color(0xFFFF6F42),
              ),
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) {
      setState(() {
        _birthdayController.text = "${picked.toLocal()}".split(' ')[0];
        final now = DateTime.now();
        int age = now.year - picked.year;
        if (now.month < picked.month ||
            (now.month == picked.month && now.day < picked.day)) {
          age--;
        }
        _ageController.text = age.toString();
      });
    }
  }

  Future<void> _pickImage() async {
    final ImagePicker picker = ImagePicker();
    final XFile? image = await picker.pickImage(
      source: ImageSource.gallery,
      // เพิ่ม requestFullMetadata เพื่อให้ได้ชื่อไฟล์เต็ม
      requestFullMetadata: true,
    );

    if (image != null) {
      final bytes = await image.readAsBytes();
      String fileName = image.name;
      fileName = fileName.replaceAll(RegExp(r'[^\w\s\-\.()]'), '_');

      setState(() {
        _imageBytes = bytes;
        _imageFileName = fileName;
        print('Image bytes loaded. Size: ${bytes.length} bytes');
        print('Original file name: $_imageFileName');
      });
    } else {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('ไม่ได้เลือกรูปภาพ'),
          backgroundColor: Colors.blueAccent,
        ),
      );
    }
  }

  Future<void> _pickLocation() async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => MapPicker(
          initialLatitude: double.tryParse(_latitudeController.text) ?? 13.7563,
          initialLongitude:
              double.tryParse(_longitudeController.text) ?? 100.5018,
        ),
      ),
    );

    if (result != null && result is Map<String, double>) {
      setState(() {
        _latitudeController.text = result['latitude']!.toString();
        _longitudeController.text = result['longitude']!.toString();
      });
    }
  }

  Future<void> _register() async {
    if (_formKey.currentState!.validate()) {
      try {
        var request = http.MultipartRequest(
          'POST',
          Uri.parse('${ApiConfig.baseUrl}${ApiConfig.register}'),
        );

        // Add text fields
        request.fields.addAll({
          'user_name': _usernameController.text.trim(),
          'user_surname': _usersurnameController.text.trim(),
          'email': _emailController.text.trim(),
          'password': _passwordController.text,
          'gender': _genderController.text.trim(),
          'age': _ageController.text.trim(),
          'address': _addressController.text.trim(),
          'phone': _phoneController.text.trim(),
          'latitude': _latitudeController.text,
          'longitude': _longitudeController.text,
        });

        // เพิ่ม debug log และตรวจสอบการส่งไฟล์
        if (_imageBytes != null && _imageFileName != null) {
          print('Preparing to upload image: $_imageFileName');
          print('Image size: ${_imageBytes!.length} bytes');

          var multipartFile = http.MultipartFile.fromBytes(
            'user_img',
            _imageBytes!,
            filename: _imageFileName,
          );
          print('MultipartFile created successfully');
          request.files.add(multipartFile);
          print('File added to request');
        } else {
          print('No image selected for upload');
        }

        final streamedResponse = await request.send();
        final response = await http.Response.fromStream(streamedResponse);
        final data = json.decode(response.body);

        if (response.statusCode == 201) {
          if (!context.mounted) return;
          AwesomeDialog(
            context: context,
            dialogType: DialogType.success,
            animType: AnimType.scale,
            title: 'ลงทะเบียนสำเร็จ',
            desc: 'ลงทะเบียนสำเร็จ',
            autoHide: const Duration(seconds: 2),
          ).show().then((_) {
            Navigator.pop(context);
          });
        } else if (response.statusCode == 400 &&
            (data['message']?.contains('อีเมลนี้ถูกใช้งานแล้ว') ?? false)) {
          if (!context.mounted) return;
          AwesomeDialog(
            context: context,
            dialogType: DialogType.error,
            animType: AnimType.scale,
            title: 'อีเมลนี้ถูกใช้งานแล้ว',
            desc: data['message'],
            btnOkOnPress: () {},
          ).show();
        } else {
          if (!context.mounted) return;
          AwesomeDialog(
            context: context,
            dialogType: DialogType.error,
            animType: AnimType.scale,
            title: 'เกิดข้อผิดพลาด',
            desc: data['message'] ?? 'เกิดข้อผิดพลาด',
            btnOkOnPress: () {},
          ).show();
        }
      } catch (e) {
        if (!context.mounted) return;
        AwesomeDialog(
          context: context,
          dialogType: DialogType.error,
          animType: AnimType.scale,
          title: 'เกิดข้อผิดพลาด',
          desc: 'เกิดข้อผิดพลาด: ${e.toString()}',
          btnOkOnPress: () {},
        ).show();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'ลงทะเบียนใหม่ สำหรับผู้ใช้',
          style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 0,
        centerTitle: false,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios),
          onPressed: () {
            Navigator.pop(context);
          },
        ),
      ),
      body: Container(
        color: Colors.grey[50],
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 30.0),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                _buildProfilePicturePicker(),
                const SizedBox(height: 30),
                _buildFormField(
                  controller: _usernameController,
                  hintText: 'กรุณากรอกชื่อของคุณ',
                  icon: Icons.person,
                ),
                _buildFormField(
                  controller: _usersurnameController,
                  hintText: 'กรุณากรอกนามสกุลของคุณ',
                  icon: Icons.person,
                ),
                _buildFormField(
                  controller: _emailController,
                  hintText: 'กรุณากรอกอีเมลของคุณ',
                  icon: Icons.mail_outline,
                  keyboardType: TextInputType.emailAddress,
                ),
                _buildFormField(
                  controller: _passwordController,
                  hintText: 'กรุณากรอกรหัสผ่านของคุณ',
                  icon: Icons.lock_outline,
                  obscureText: true,
                ),
                _buildFormField(
                  controller: _birthdayController,
                  hintText: 'กรอกวันเกิด',
                  icon: Icons.calendar_today,
                  readOnly: true,
                  onTap: () => _selectDate(context),
                ),
                Padding(
                  padding: const EdgeInsets.only(bottom: 16.0),
                  child: Row(
                    children: [
                      Expanded(
                        child: _buildDropdownField(
                          controller: _genderController,
                          hintText: 'เพศของคุณ',
                          icon: Icons.people_alt_outlined,
                          items: const ['ชาย', 'หญิง', 'อื่นๆ'],
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: _buildFormField(
                          controller: _ageController,
                          hintText: 'อายุของคุณจะเเสดงหลังจากเลือกวันเกิด',
                          icon: null,
                          keyboardType: TextInputType.number,
                          readOnly: true,
                          enabled: false,
                        ),
                      ),
                    ],
                  ),
                ),
                _buildFormField(
                  controller: _addressController,
                  hintText: 'กรุณากรอกที่อยู่ของคุณ',
                  icon: Icons.home_outlined,
                ),
                _buildFormField(
                  controller: _phoneController,
                  hintText: 'กรุณากรอกเบอร์มือถือของคุณ',
                  icon: Icons.phone_outlined,
                  keyboardType: TextInputType.phone,
                ),
                _buildLocationPicker(),
                const SizedBox(height: 32),
                SizedBox(
                  width: double.infinity,
                  height: 55,
                  child: ElevatedButton(
                    onPressed: () {
                      _register();
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFFF6F42),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(15),
                      ),
                      elevation: 5,
                      shadowColor: const Color(0xFFFF6F42).withOpacity(0.4),
                    ),
                    child: const Text(
                      'ลงทะเบียนผู้ใช้',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.8,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFormField({
    required TextEditingController controller,
    required String hintText,
    required IconData? icon,
    bool obscureText = false,
    TextInputType keyboardType = TextInputType.text,
    bool readOnly = false,
    VoidCallback? onTap,
    bool enabled = true,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16.0),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(15),
          boxShadow: [
            BoxShadow(
              color: Colors.grey.withOpacity(0.15),
              spreadRadius: 2,
              blurRadius: 8,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: TextFormField(
          controller: controller,
          obscureText: obscureText ? _obscurePassword : false,
          keyboardType: keyboardType,
          readOnly: readOnly,
          onTap: onTap,
          enabled: enabled,
          decoration: InputDecoration(
            hintText: hintText,
            hintStyle: TextStyle(color: Colors.grey[500]),
            prefixIcon:
                icon != null ? Icon(icon, color: Colors.grey[600]) : null,
            suffixIcon: obscureText
                ? IconButton(
                    icon: Icon(
                      _obscurePassword
                          ? Icons.visibility_off
                          : Icons.visibility,
                      color: Colors.grey[600],
                    ),
                    onPressed: () {
                      setState(() {
                        _obscurePassword = !_obscurePassword;
                      });
                    },
                  )
                : null,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(15),
              borderSide: BorderSide.none,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(15),
              borderSide: BorderSide.none,
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(15),
              borderSide: const BorderSide(color: Color(0xFFFF6F42), width: 2),
            ),
            filled: true,
            fillColor: Colors.white,
            contentPadding:
                const EdgeInsets.symmetric(vertical: 18, horizontal: 15),
          ),
          validator: (value) {
            if (enabled && (value == null || value.isEmpty)) {
              return 'กรุณากรอกข้อมูล';
            }
            return null;
          },
        ),
      ),
    );
  }

  Widget _buildDropdownField({
    required TextEditingController controller,
    required String hintText,
    required IconData? icon,
    required List<String> items,
  }) {
    return Container(
      width: MediaQuery.of(context).size.width * 0.43,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.15),
            spreadRadius: 2,
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: DropdownButtonFormField<String>(
        value: controller.text.isNotEmpty ? controller.text : null,
        isExpanded: true,
        decoration: InputDecoration(
          hintText: hintText,
          hintStyle: TextStyle(
            color: Colors.grey[500],
            fontSize: 14,
          ),
          prefixIcon: icon != null ? Icon(icon, color: Colors.grey[600]) : null,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(15),
            borderSide: BorderSide.none,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(15),
            borderSide: BorderSide.none,
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(15),
            borderSide: const BorderSide(color: Color(0xFFFF6F42), width: 2),
          ),
          filled: true,
          fillColor: Colors.white,
          contentPadding:
              const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
        ),
        items: items.map((String value) {
          return DropdownMenuItem<String>(
            value: value,
            child: Text(
              value,
              style: const TextStyle(fontSize: 14),
            ),
          );
        }).toList(),
        onChanged: (String? newValue) {
          setState(() {
            controller.text = newValue!;
          });
        },
        validator: (value) =>
            value == null || value.isEmpty ? 'กรุณาเลือก${hintText}' : null,
      ),
    );
  }

  Widget _buildProfilePicturePicker() {
    print(
        'Building profile picture picker. _imageBytes is null: ${_imageBytes == null}');
    if (_imageBytes != null) {
      print(
          'Image bytes size in _buildProfilePicturePicker: ${_imageBytes!.length} bytes');
    }

    return Center(
      child: Stack(
        children: [
          CircleAvatar(
            radius: 60,
            backgroundColor: Colors.grey[200],
            backgroundImage:
                _imageBytes != null ? MemoryImage(_imageBytes!) : null,
            child: _imageBytes == null
                ? Icon(
                    Icons.person,
                    size: 60,
                    color: Colors.grey[600],
                  )
                : null,
          ),
          Positioned(
            bottom: 0,
            right: 0,
            child: GestureDetector(
              onTap: _pickImage,
              child: Container(
                decoration: BoxDecoration(
                  color: const Color(0xFFFF6F42),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: Colors.white, width: 2),
                ),
                padding: const EdgeInsets.all(8),
                child: const Icon(
                  Icons.camera_alt,
                  color: Colors.white,
                  size: 20,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLocationPicker() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16.0),
      child: Column(
        children: [
          Container(
            height: 200,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(15),
              boxShadow: [
                BoxShadow(
                  color: Colors.grey.withOpacity(0.15),
                  spreadRadius: 2,
                  blurRadius: 8,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(15),
              child: _latitudeController.text.isNotEmpty
                  ? GoogleMap(
                      initialCameraPosition: CameraPosition(
                        target: LatLng(
                          double.parse(_latitudeController.text),
                          double.parse(_longitudeController.text),
                        ),
                        zoom: 15,
                      ),
                      markers: {
                        Marker(
                          markerId: const MarkerId('selected_location'),
                          position: LatLng(
                            double.parse(_latitudeController.text),
                            double.parse(_longitudeController.text),
                          ),
                        ),
                      },
                      liteModeEnabled: true,
                      zoomControlsEnabled: false,
                      scrollGesturesEnabled: false,
                      rotateGesturesEnabled: false,
                      tiltGesturesEnabled: false,
                      zoomGesturesEnabled: false,
                    )
                  : const Center(
                      child: Text('กรุณาเลือกตำแหน่งที่ตั้ง'),
                    ),
            ),
          ),
          const SizedBox(height: 8),
          ElevatedButton.icon(
            onPressed: _pickLocation,
            icon: const Icon(Icons.location_on),
            label: const Text('เลือกตำแหน่งที่ตั้ง'),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFFF6F42),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(15),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _usersurnameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _birthdayController.dispose();
    _genderController.dispose();
    _addressController.dispose();
    _phoneController.dispose();
    _ageController.dispose();
    _latitudeController.dispose();
    _longitudeController.dispose();
    super.dispose();
  }
}
