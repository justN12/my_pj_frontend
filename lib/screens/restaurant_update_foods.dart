import 'dart:io';
import 'dart:convert';
import 'dart:typed_data';
import 'restaurant_post.dart';
import '../config/api_config.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;

class RestaurantUpdateFoodsScreen extends StatefulWidget {
  final String restaurantId;
  final String email;
  final Map<String, dynamic> postData;

  const RestaurantUpdateFoodsScreen({
    Key? key,
    required this.restaurantId,
    required this.email,
    required this.postData,
  }) : super(key: key);

  @override
  State<RestaurantUpdateFoodsScreen> createState() =>
      _RestaurantUpdateFoodsScreenState();
}

class _RestaurantUpdateFoodsScreenState
    extends State<RestaurantUpdateFoodsScreen> {
  List<XFile> _selectedImages = [];
  List<Map<String, dynamic>> _existingImages = [];
  final int _maxImages = 5;
  final _formKey = GlobalKey<FormState>();
  final _postNameController = TextEditingController();
  final _postDetailController = TextEditingController();
  final _priceNormalController = TextEditingController();
  final _priceSpecialController = TextEditingController();
  final _postQuantityController = TextEditingController();
  final _savedWasteController = TextEditingController();
  DateTime? _expirationDate;

  List<Map<String, dynamic>> _foodTypes = [];
  String? _selectedFoodTypeId;
  bool _isLoadingFoodTypes = true;

  final List<String> _priceOptions = [
    '10',
    '20',
    '30',
    '40',
    '50',
    '60',
    '70',
    '80',
    'กรอกราคาเอง'
  ];

  @override
  void initState() {
    super.initState();
    _loadPostData();
    _fetchFoodTypes();
  }

  void _loadPostData() {
    final post = widget.postData;

    _postNameController.text = post['post_name'] ?? '';
    _postDetailController.text = post['post_detail'] ?? '';
    _priceNormalController.text = post['price_normal']?.toString() ?? '';
    _priceSpecialController.text = post['price_special']?.toString() ?? '';
    _postQuantityController.text = post['post_quantity']?.toString() ?? '';
    _savedWasteController.text = post['saved_waste']?.toString() ?? '';
    _selectedFoodTypeId = post['typefood_id']?.toString();

    // Parse expiration date
    if (post['expiration_date'] != null) {
      try {
        // Convert from Thai format to DateTime
        String dateStr = post['expiration_date'];
        List<String> parts = dateStr.split(' ');
        if (parts.length >= 2) {
          List<String> dateParts = parts[0].split('/');
          List<String> timeParts = parts[1].split(':');

          if (dateParts.length == 3 && timeParts.length >= 2) {
            int day = int.parse(dateParts[0]);
            int month = int.parse(dateParts[1]);
            int year = int.parse(dateParts[2]);
            int hour = int.parse(timeParts[0]);
            int minute = int.parse(timeParts[1]);

            _expirationDate = DateTime(year, month, day, hour, minute);
          }
        }
      } catch (e) {
        print('Error parsing expiration date: $e');
      }
    }

    // Load existing images
    if (post['img_path'] is List) {
      _existingImages = List<Map<String, dynamic>>.from(post['img_path']);
    }
  }

  Future<void> _fetchFoodTypes() async {
    try {
      setState(() {
        _isLoadingFoodTypes = true;
      });

      final response = await http.get(
        Uri.parse('${ApiConfig.baseUrl}${ApiConfig.foodType}'),
        headers: {'Content-Type': 'application/json'},
      );

      if (response.statusCode == 200) {
        final List<dynamic> data = jsonDecode(response.body);
        setState(() {
          _foodTypes = List<Map<String, dynamic>>.from(data);
          _isLoadingFoodTypes = false;
        });
      } else {
        setState(() {
          _isLoadingFoodTypes = false;
        });
      }
    } catch (e) {
      setState(() {
        _isLoadingFoodTypes = false;
      });
      print('Error fetching food types: $e');
    }
  }

  Future<void> _pickImages() async {
    final ImagePicker picker = ImagePicker();
    int totalImages = _existingImages.length + _selectedImages.length;

    if (totalImages >= _maxImages) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('สามารถเลือกรูปภาพได้สูงสุด $_maxImages รูป'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    final List<XFile> images = await picker.pickMultiImage();
    if (images.isNotEmpty) {
      int remainingSlots = _maxImages - totalImages;
      setState(() {
        _selectedImages.addAll(images.take(remainingSlots));
      });

      if (images.length > remainingSlots) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('เลือกได้เพียง $remainingSlots รูปเพิ่มเติม'),
            backgroundColor: Colors.orange,
          ),
        );
      }
    }
  }

  void _removeNewImage(int index) {
    setState(() {
      _selectedImages.removeAt(index);
    });
  }

  void _removeExistingImage(int index) {
    setState(() {
      _existingImages.removeAt(index);
    });
  }

  Future<void> _pickDateTime() async {
    final DateTime? date = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 7)),
    );
    if (date != null) {
      final TimeOfDay? time = await showTimePicker(
        context: context,
        initialTime: TimeOfDay.now(),
        builder: (BuildContext context, Widget? child) {
          return MediaQuery(
            data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
            child: child!,
          );
        },
      );
      if (time != null) {
        setState(() {
          _expirationDate = DateTime(
            date.year,
            date.month,
            date.day,
            time.hour,
            time.minute,
          );
        });
      }
    }
  }

  String _formatDateTime(DateTime dateTime) {
    String year = dateTime.year.toString().padLeft(4, '0');
    String month = dateTime.month.toString().padLeft(2, '0');
    String day = dateTime.day.toString().padLeft(2, '0');
    String hour = dateTime.hour.toString().padLeft(2, '0');
    String minute = dateTime.minute.toString().padLeft(2, '0');
    return '$year-$month-$day $hour:$minute';
  }

  @override
  Widget build(BuildContext context) {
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
          'แก้ไขรายการอาหาร',
          style: TextStyle(
            color: Colors.black,
            fontSize: 24,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildImageSection(),
              const SizedBox(height: 24),
              _buildTextField(
                controller: _postNameController,
                label: 'ชื่ออาหาร',
                hint: 'กรุณากรอกชื่ออาหาร',
              ),
              const SizedBox(height: 16),
              _buildTextField(
                controller: _postDetailController,
                label: 'รายละเอียด/คำอธิบาย',
                hint: 'กรุณากรอกรายละเอียด',
                maxLines: 3,
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'จำนวน',
                          style: TextStyle(
                              fontSize: 16, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 8),
                        TextFormField(
                          controller: _postQuantityController,
                          keyboardType: TextInputType.number,
                          decoration: InputDecoration(
                            hintText: '0',
                            filled: true,
                            fillColor: Colors.white,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide.none,
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide(color: Colors.grey[300]!),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide:
                                  const BorderSide(color: Colors.deepOrange),
                            ),
                            contentPadding: const EdgeInsets.all(16),
                          ),
                          validator: (value) {
                            if (value == null || value.isEmpty) {
                              return 'กรุณากรอกจำนวน';
                            }
                            return null;
                          },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'ปริมาณ (กล่อง/ชิ้น)',
                          style: TextStyle(
                              fontSize: 16, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 8),
                        TextFormField(
                          controller: _savedWasteController,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          decoration: InputDecoration(
                            hintText: '0.0',
                            filled: true,
                            fillColor: Colors.white,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide.none,
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide(color: Colors.grey[300]!),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide:
                                  const BorderSide(color: Colors.deepOrange),
                            ),
                            contentPadding: const EdgeInsets.all(16),
                          ),
                          validator: (value) {
                            if (value == null || value.isEmpty) {
                              return 'กรุณากรอกปริมาณ';
                            }
                            final num? val = num.tryParse(value);
                            if (val == null || val < 0) {
                              return 'กรุณากรอกตัวเลขที่ถูกต้อง (>= 0)';
                            }
                            return null;
                          },
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'ประเภทอาหาร',
                          style: TextStyle(
                              fontSize: 16, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 8),
                        _isLoadingFoodTypes
                            ? Container(
                                padding: const EdgeInsets.all(16),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: Colors.grey[300]!),
                                ),
                                child: const Center(
                                    child: CircularProgressIndicator()),
                              )
                            : DropdownButtonFormField<String>(
                                value: _selectedFoodTypeId,
                                decoration: InputDecoration(
                                  hintText: 'เลือกประเภทอาหาร',
                                  filled: true,
                                  fillColor: Colors.white,
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    borderSide: BorderSide.none,
                                  ),
                                  enabledBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    borderSide:
                                        BorderSide(color: Colors.grey[300]!),
                                  ),
                                  focusedBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    borderSide: const BorderSide(
                                        color: Colors.deepOrange),
                                  ),
                                  contentPadding: const EdgeInsets.all(16),
                                ),
                                isExpanded: true,
                                style: const TextStyle(
                                    color: Colors.black, fontSize: 16),
                                items: _foodTypes.map((foodType) {
                                  return DropdownMenuItem<String>(
                                    value: foodType['typefood_id'].toString(),
                                    child: Text(
                                      foodType['type_food_name'],
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(fontSize: 14),
                                    ),
                                  );
                                }).toList(),
                                onChanged: (String? newValue) {
                                  setState(() {
                                    _selectedFoodTypeId = newValue;
                                  });
                                },
                                validator: (value) {
                                  if (value == null || value.isEmpty) {
                                    return 'กรุณาเลือกประเภทอาหาร';
                                  }
                                  return null;
                                },
                              ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: _buildPriceField(
                      controller: _priceNormalController,
                      label: 'ราคา',
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: _buildPriceField(
                      controller: _priceSpecialController,
                      label: 'ราคาที่ลด',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'วันและเวลาหมดอายุ',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  InkWell(
                    onTap: _pickDateTime,
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.grey[300]!),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            _expirationDate != null
                                ? _formatDateTime(_expirationDate!)
                                : 'เลือกวันและเวลาหมดอายุ',
                            style: TextStyle(
                              color: _expirationDate != null
                                  ? Colors.black
                                  : Colors.grey[600],
                            ),
                          ),
                          const Icon(Icons.calendar_today),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 32),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _submitForm,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.deepOrange,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text(
                    'บันทึกการแก้ไข',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildImageSection() {
    int totalImages = _existingImages.length + _selectedImages.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'รูปภาพอาหาร',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            Text(
              '$totalImages/$_maxImages รูป',
              style: TextStyle(
                fontSize: 14,
                color: Colors.grey[600],
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (totalImages > 0)
          Container(
            height: 120,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              itemCount: _existingImages.length +
                  _selectedImages.length +
                  (totalImages < _maxImages ? 1 : 0),
              itemBuilder: (context, index) {
                if (index < _existingImages.length) {
                  // Existing images
                  return _buildExistingImageItem(_existingImages[index], index);
                } else if (index <
                    _existingImages.length + _selectedImages.length) {
                  // New selected images
                  int newIndex = index - _existingImages.length;
                  return _buildNewImageItem(
                      _selectedImages[newIndex], newIndex);
                } else {
                  // Add image button
                  return _buildAddImageButton();
                }
              },
            ),
          )
        else
          GestureDetector(
            onTap: _pickImages,
            child: Container(
              height: 200,
              width: double.infinity,
              decoration: BoxDecoration(
                color: Colors.grey[200],
                borderRadius: BorderRadius.circular(15),
                border: Border.all(
                    color: Colors.grey[300]!,
                    width: 2,
                    style: BorderStyle.solid),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.add_photo_alternate,
                      size: 40, color: Colors.grey[600]),
                  const SizedBox(height: 8),
                  Text(
                    'เพิ่มรูปภาพ (สูงสุด $_maxImages รูป)',
                    style: TextStyle(color: Colors.grey[600], fontSize: 16),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildExistingImageItem(Map<String, dynamic> imageData, int index) {
    String imageUrl = '${ApiConfig.baseUrl}${imageData['img_path']}';

    return Container(
      width: 100,
      height: 100,
      margin: const EdgeInsets.only(right: 8),
      child: Stack(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.network(
              imageUrl,
              width: 100,
              height: 100,
              fit: BoxFit.cover,
              errorBuilder: (context, error, stackTrace) => Container(
                width: 100,
                height: 100,
                color: Colors.grey[300],
                child: const Center(child: Icon(Icons.error)),
              ),
            ),
          ),
          Positioned(
            top: 4,
            right: 4,
            child: GestureDetector(
              onTap: () => _removeExistingImage(index),
              child: Container(
                decoration: const BoxDecoration(
                  color: Colors.red,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.close,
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

  Widget _buildNewImageItem(XFile imageFile, int index) {
    return Container(
      width: 100,
      height: 100,
      margin: const EdgeInsets.only(right: 8),
      child: Stack(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: kIsWeb
                ? FutureBuilder<Uint8List>(
                    future: imageFile.readAsBytes(),
                    builder: (context, snapshot) {
                      if (snapshot.hasData) {
                        return Image.memory(
                          snapshot.data!,
                          width: 100,
                          height: 100,
                          fit: BoxFit.cover,
                        );
                      } else {
                        return Container(
                          width: 100,
                          height: 100,
                          color: Colors.grey[300],
                          child:
                              const Center(child: CircularProgressIndicator()),
                        );
                      }
                    },
                  )
                : Image.file(
                    File(imageFile.path),
                    width: 100,
                    height: 100,
                    fit: BoxFit.cover,
                  ),
          ),
          Positioned(
            top: 4,
            right: 4,
            child: GestureDetector(
              onTap: () => _removeNewImage(index),
              child: Container(
                decoration: const BoxDecoration(
                  color: Colors.red,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.close,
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

  Widget _buildAddImageButton() {
    return Container(
      width: 100,
      height: 100,
      margin: const EdgeInsets.only(right: 8),
      child: GestureDetector(
        onTap: _pickImages,
        child: Container(
          decoration: BoxDecoration(
            color: Colors.grey[200],
            borderRadius: BorderRadius.circular(12),
            border:
                Border.all(color: Colors.grey[300]!, style: BorderStyle.solid),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.add, size: 24, color: Colors.grey[600]),
              const SizedBox(height: 4),
              Text(
                'เพิ่มรูป',
                style: TextStyle(fontSize: 12, color: Colors.grey[600]),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required String hint,
    TextInputType? keyboardType,
    int maxLines = 1,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        TextFormField(
          controller: controller,
          keyboardType: keyboardType,
          maxLines: maxLines,
          decoration: InputDecoration(
            hintText: hint,
            filled: true,
            fillColor: Colors.white,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide.none,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: Colors.grey[300]!),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: Colors.deepOrange),
            ),
            contentPadding: const EdgeInsets.all(16),
          ),
          validator: (value) {
            if (value == null || value.isEmpty) {
              return 'กรุณากรอกข้อมูล';
            }
            return null;
          },
        ),
      ],
    );
  }

  Widget _buildPriceField({
    required TextEditingController controller,
    required String label,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        TextFormField(
          controller: controller,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
            hintText: 'เลือกหรือกรอกราคา',
            filled: true,
            fillColor: Colors.white,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide.none,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: Colors.grey[300]!),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: Colors.deepOrange),
            ),
            contentPadding: const EdgeInsets.all(16),
            prefixText: '฿',
            suffixIcon: PopupMenuButton<String>(
              icon: const Icon(Icons.arrow_drop_down),
              onSelected: (String value) {
                setState(() {
                  controller.text = value;
                });
              },
              itemBuilder: (BuildContext context) {
                return _priceOptions
                    .where((option) => option != 'กรอกราคาเอง')
                    .map((String value) {
                  return PopupMenuItem<String>(
                    value: value,
                    child: Text('฿$value'),
                  );
                }).toList();
              },
            ),
          ),
          validator: (value) {
            if (value == null || value.isEmpty) {
              return 'กรุณากรอกราคา';
            }
            final num? val = num.tryParse(value);
            if (val == null || val < 0) {
              return 'กรุณากรอกตัวเลขที่ถูกต้อง (>= 0)';
            }
            return null;
          },
        ),
      ],
    );
  }

  void _submitForm() async {
    if (_formKey.currentState!.validate()) {
      if (_expirationDate == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('กรุณาเลือกวันและเวลาหมดอายุ'),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }

      try {
        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (BuildContext context) {
            return const Center(child: CircularProgressIndicator());
          },
        );

        // ใช้ ISO8601 format สำหรับวันหมดอายุ
        String expDate = _expirationDate!.toIso8601String();

        // Prepare removed image IDs
        List<String> removedImageIds = [];
        if (widget.postData['img_path'] is List) {
          List<Map<String, dynamic>> originalImages =
              List<Map<String, dynamic>>.from(widget.postData['img_path']);
          for (var img in originalImages) {
            if (!_existingImages.any((e) => e['img_path'] == img['img_path'])) {
              removedImageIds.add(img['foods_id'].toString());
            }
          }
        }

        var uri =
            Uri.parse('${ApiConfig.baseUrl}${ApiConfig.restaurantUpdateFoods}');
        var request = http.MultipartRequest('POST', uri);

        request.fields['post_id'] = widget.postData['post_id'].toString();
        request.fields['restaurants_id'] = widget.restaurantId;
        request.fields['post_name'] = _postNameController.text;
        request.fields['post_detail'] = _postDetailController.text;
        request.fields['price_normal'] = _priceNormalController.text;
        request.fields['price_special'] = _priceSpecialController.text;
        request.fields['post_quantity'] = _postQuantityController.text;
        request.fields['saved_waste'] = _savedWasteController.text;
        request.fields['expiration_date'] = expDate;
        request.fields['typefood_id'] = _selectedFoodTypeId ?? '';
        if (removedImageIds.isNotEmpty) {
          request.fields['removed_img_ids'] = jsonEncode(removedImageIds);
        }

        // Attach new images
        for (int i = 0; i < _selectedImages.length; i++) {
          XFile img = _selectedImages[i];
          if (kIsWeb) {
            Uint8List bytes = await img.readAsBytes();
            request.files.add(http.MultipartFile.fromBytes(
              'images[]',
              bytes,
              filename: img.name,
            ));
          } else {
            request.files.add(await http.MultipartFile.fromPath(
              'images[]',
              img.path,
              filename: img.name,
            ));
          }
        }

        var response = await request.send();
        Navigator.of(context, rootNavigator: true).pop();

        if (response.statusCode == 200) {
          var respStr = await response.stream.bytesToString();
          var respJson = jsonDecode(respStr);
          if (respJson['success'] == true) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('แก้ไขข้อมูลสำเร็จ'),
                backgroundColor: Colors.green,
              ),
            );
            Navigator.pushReplacement(
              context,
              MaterialPageRoute(
                builder: (context) => RestaurantPostScreen(
                  restaurantId: widget.restaurantId,
                  email: widget.email,
                ),
              ),
            );
          } else {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(respJson['message'] ?? 'เกิดข้อผิดพลาด'),
                backgroundColor: Colors.red,
              ),
            );
          }
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content:
                  Text('เกิดข้อผิดพลาดในการแก้ไข (${response.statusCode})'),
              backgroundColor: Colors.red,
            ),
          );
        }
      } catch (e) {
        Navigator.of(context, rootNavigator: true).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('เกิดข้อผิดพลาดในการแก้ไข: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  void dispose() {
    _postNameController.dispose();
    _postDetailController.dispose();
    _priceNormalController.dispose();
    _priceSpecialController.dispose();
    _postQuantityController.dispose();
    _savedWasteController.dispose();
    super.dispose();
  }
}
