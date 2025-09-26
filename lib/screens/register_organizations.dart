import 'dart:convert';
import 'dart:typed_data';
import 'map_picker.dart';
import '../config/api_config.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:awesome_dialog/awesome_dialog.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

class RegisterOrganizationScreen extends StatefulWidget {
  const RegisterOrganizationScreen({super.key});

  @override
  State<RegisterOrganizationScreen> createState() =>
      _RegisterOrganizationScreenState();
}

class _RegisterOrganizationScreenState
    extends State<RegisterOrganizationScreen> {
  final _formKey = GlobalKey<FormState>();
  final _organizationNameController = TextEditingController();
  final _organizationOwnerController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _phoneController = TextEditingController();
  final _addressController = TextEditingController();
  final _latitudeController = TextEditingController();
  final _longitudeController = TextEditingController();

  Uint8List? _imageBytes;
  String? _imageFileName;
  bool _obscurePassword = true;
  Uint8List? _licenseImageBytes;
  String? _licenseImageFileName;

  Future<void> _pickImage() async {
    final ImagePicker picker = ImagePicker();
    final XFile? image = await picker.pickImage(
      source: ImageSource.gallery,
      requestFullMetadata: true,
    );

    if (image != null) {
      final bytes = await image.readAsBytes();
      String fileName = image.name;
      fileName = fileName.replaceAll(RegExp(r'[^\w\s\-\.()]'), '_');

      setState(() {
        _imageBytes = bytes;
        _imageFileName = fileName;
      });
    }
  }

  Future<void> _pickLicenseImage() async {
    final ImagePicker picker = ImagePicker();
    final XFile? image = await picker.pickImage(
      source: ImageSource.gallery,
      requestFullMetadata: true,
    );

    if (image != null) {
      final bytes = await image.readAsBytes();
      String fileName = image.name;
      fileName = fileName.replaceAll(RegExp(r'[^\w\s\-\.()]'), '_');

      setState(() {
        _licenseImageBytes = bytes;
        _licenseImageFileName = fileName;
      });
    }
  }

  Future<void> _register() async {
    if (_formKey.currentState!.validate()) {
      try {
        var request = http.MultipartRequest(
          'POST',
          Uri.parse('${ApiConfig.baseUrl}${ApiConfig.registerOrganization}'),
        );

        final cleanPassword = _passwordController.text.trim();
        if (cleanPassword.length < 6) {
          throw Exception("รหัสผ่านต้องมีความยาวอย่างน้อย 6 ตัว");
        }

        request.fields.addAll({
          'organizations_name': _organizationNameController.text.trim(),
          'official_representative': _organizationOwnerController.text.trim(),
          'email': _emailController.text.trim(),
          'password': cleanPassword,
          'phone': _phoneController.text.trim(),
          'address': _addressController.text.trim(),
          'latitude': _latitudeController.text,
          'longitude': _longitudeController.text,
        });

        if (_imageBytes != null && _imageFileName != null) {
          var multipartFile = http.MultipartFile.fromBytes(
            'image_url',
            _imageBytes!,
            filename: _imageFileName,
          );
          request.files.add(multipartFile);
        }

        if (_licenseImageBytes != null && _licenseImageFileName != null) {
          var licenseFile = http.MultipartFile.fromBytes(
            'coi',
            _licenseImageBytes!,
            filename: _licenseImageFileName,
          );
          request.files.add(licenseFile);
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
            desc: 'ลงทะเบียนสำเร็จ กรุณารอการตอบกลับการอนุมัติจากผู้ดูแลระบบ',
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
          'ลงทะเบียนองค์กร',
          style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 0,
        centerTitle: false,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios),
          onPressed: () => Navigator.pop(context),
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
                  controller: _organizationNameController,
                  label: 'ชื่อองค์กร',
                  hint: 'กรุณากรอกชื่อองค์กร',
                  icon: Icons.business,
                ),
                _buildFormField(
                  controller: _organizationOwnerController,
                  label: 'ชื่อผู้ดูแลองค์กร',
                  hint: 'กรุณากรอกชื่อผู้ดูแล',
                  icon: Icons.person,
                ),
                _buildFormField(
                  controller: _emailController,
                  label: 'อีเมล',
                  hint: 'กรุณากรอกอีเมล',
                  icon: Icons.email_outlined,
                  keyboardType: TextInputType.emailAddress,
                ),
                _buildFormField(
                  controller: _passwordController,
                  label: 'รหัสผ่าน',
                  hint: 'กรุณากรอกรหัสผ่าน',
                  icon: Icons.lock_outline,
                  obscureText: true,
                ),
                _buildFormField(
                  controller: _phoneController,
                  label: 'เบอร์โทรศัพท์',
                  hint: 'กรุณากรอกเบอร์โทรศัพท์',
                  icon: Icons.phone,
                  keyboardType: TextInputType.phone,
                ),
                _buildFormField(
                  controller: _addressController,
                  label: 'ที่อยู่องค์กร',
                  hint: 'กรุณากรอกที่อยู่',
                  icon: Icons.location_on,
                  maxLines: 3,
                ),
                _buildLocationPicker(),
                _buildLicenseImagePicker(),
                const SizedBox(height: 32),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: _register,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFFF6F42),
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text(
                      'ลงทะเบียน',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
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

  // Helper widgets from register_restaurants.dart
  Widget _buildFormField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    bool obscureText = false,
    TextInputType? keyboardType,
    int maxLines = 1,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          TextFormField(
            controller: controller,
            obscureText: obscureText && _obscurePassword,
            keyboardType: keyboardType,
            maxLines: maxLines,
            decoration: InputDecoration(
              hintText: hint,
              prefixIcon: Icon(icon),
              suffixIcon: obscureText
                  ? IconButton(
                      icon: Icon(
                        _obscurePassword
                            ? Icons.visibility_off
                            : Icons.visibility,
                      ),
                      onPressed: () {
                        setState(() {
                          _obscurePassword = !_obscurePassword;
                        });
                      },
                    )
                  : null,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: Colors.grey.shade300),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Color(0xFFFF6F42)),
              ),
            ),
            validator: (value) {
              if (value == null || value.isEmpty) {
                return 'กรุณากรอกข้อมูล';
              }
              return null;
            },
          ),
        ],
      ),
    );
  }

  Widget _buildProfilePicturePicker() {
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
                    Icons.business,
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
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.grey.shade300),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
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
                    )
                  : const Center(
                      child: Text('กรุณาเลือกตำแหน่งที่ตั้ง'),
                    ),
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () async {
                final result = await Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => MapPicker(
                      initialLatitude:
                          double.tryParse(_latitudeController.text) ?? 13.7563,
                      initialLongitude:
                          double.tryParse(_longitudeController.text) ??
                              100.5018,
                    ),
                  ),
                );

                if (result != null && result is Map<String, double>) {
                  setState(() {
                    _latitudeController.text = result['latitude']!.toString();
                    _longitudeController.text = result['longitude']!.toString();
                  });
                }
              },
              icon: const Icon(Icons.location_on),
              label: const Text('เลือกตำแหน่งที่ตั้ง'),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFFF6F42),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLicenseImagePicker() {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'เอกสารจดทะเบียนองค์กร',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          Container(
            height: 200,
            width: double.infinity,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.grey.shade300),
            ),
            child: _licenseImageBytes != null
                ? ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.memory(
                      _licenseImageBytes!,
                      fit: BoxFit.cover,
                    ),
                  )
                : Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.upload_file,
                            size: 48, color: Colors.grey[400]),
                        const SizedBox(height: 8),
                        Text(
                          'อัพโหลดเอกสารจดทะเบียนองค์กร',
                          style: TextStyle(
                            fontSize: 14,
                            color: Colors.grey[600],
                          ),
                        ),
                      ],
                    ),
                  ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: _pickLicenseImage,
              icon: const Icon(Icons.upload_file),
              label: const Text('อัพโหลดเอกสาร'),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFFF6F42),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _organizationNameController.dispose();
    _organizationOwnerController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    _latitudeController.dispose();
    _longitudeController.dispose();
    super.dispose();
  }
}
