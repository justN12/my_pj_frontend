import 'dart:convert';
import 'dart:typed_data';
import '../config/api_config.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:awesome_dialog/awesome_dialog.dart';

class UploadFileScreen extends StatefulWidget {
  final String userType; // 'restaurant' or 'organization'
  final String userId;
  final String email;
  final String name; // เพิ่มรับชื่อร้าน/องค์กร

  const UploadFileScreen({
    super.key,
    required this.userType,
    required this.userId,
    required this.email,
    required this.name,
  });

  @override
  State<UploadFileScreen> createState() => _UploadFileScreenState();
}

class _UploadFileScreenState extends State<UploadFileScreen> {
  Uint8List? _fileBytes;
  String? _fileName;
  bool _isLoading = false;

  Future<void> _pickFile() async {
    final ImagePicker picker = ImagePicker();
    final XFile? file = await picker.pickImage(source: ImageSource.gallery);
    if (file != null) {
      final bytes = await file.readAsBytes();
      setState(() {
        _fileBytes = bytes;
        _fileName = file.name.replaceAll(RegExp(r'[^\w\s\-\.()]'), '_');
      });
    }
  }

  Future<void> _uploadFile() async {
    if (_fileBytes == null || _fileName == null) return;
    setState(() => _isLoading = true);

    var request = http.MultipartRequest(
      'POST',
      Uri.parse('${ApiConfig.baseUrl}upload_file.php'),
    );
    request.fields['id'] = widget.userId;
    request.fields['type'] = widget.userType;
    request.files.add(http.MultipartFile.fromBytes(
      widget.userType == 'restaurant' ? 'restaurant_license' : 'coi',
      _fileBytes!,
      filename: _fileName!,
    ));

    try {
      final streamedResponse = await request.send();
      final response = await http.Response.fromStream(streamedResponse);
      final data = json.decode(response.body);

      if (response.statusCode == 200) {
        if (!context.mounted) return;
        AwesomeDialog(
          context: context,
          dialogType: DialogType.success,
          animType: AnimType.scale,
          title: 'อัปโหลดสำเร็จ',
          desc: 'อัปโหลดเอกสารเรียบร้อย กรุณารอการอนุมัติจากผู้ดูแลระบบ',
          autoHide: const Duration(seconds: 2),
        ).show().then((_) {
          Navigator.pop(context);
        });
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
        desc: 'เกิดข้อผิดพลาด: $e',
        btnOkOnPress: () {},
      ).show();
    } finally {
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final label = widget.userType == 'restaurant'
        ? 'ใบอนุญาตร้านอาหาร'
        : 'เอกสารจดทะเบียนองค์กร';
    final typeLabel = widget.userType == 'restaurant' ? 'ร้านอาหาร' : 'องค์กร';
    return Scaffold(
      appBar: AppBar(
        title: Text('อัปโหลด $label ใหม่'),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 0,
      ),
      body: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          children: [
            Text(
              'ประเภท: $typeLabel',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 4),
            Text(
              'ชื่อ$typeLabel: ${widget.name}',
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 4),
            Text(
              'อีเมล: ${widget.email}',
              style: const TextStyle(fontSize: 15, color: Colors.grey),
            ),
            const SizedBox(height: 16),
            Container(
              height: 200,
              width: double.infinity,
              decoration: BoxDecoration(
                color: Colors.grey[100],
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.grey.shade300),
              ),
              child: _fileBytes != null
                  ? ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Image.memory(_fileBytes!, fit: BoxFit.cover),
                    )
                  : Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.upload_file,
                              size: 48, color: Colors.grey[400]),
                          const SizedBox(height: 8),
                          Text('เลือกไฟล์ $label',
                              style: TextStyle(
                                  fontSize: 14, color: Colors.grey[600])),
                        ],
                      ),
                    ),
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: _isLoading ? null : _pickFile,
              icon: const Icon(Icons.upload_file),
              label: Text('เลือกไฟล์'),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFFF6F42),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
            ),
            const SizedBox(height: 32),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed:
                    (_fileBytes != null && !_isLoading) ? _uploadFile : null,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFFF6F42),
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
                child: _isLoading
                    ? const CircularProgressIndicator(color: Colors.white)
                    : Text('อัปโหลด $label ใหม่',
                        style: const TextStyle(
                            fontSize: 14, fontWeight: FontWeight.bold)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
