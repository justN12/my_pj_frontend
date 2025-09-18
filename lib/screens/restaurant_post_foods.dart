import 'dart:io';
import 'dart:convert';
import 'dart:typed_data';
import 'restaurant_post.dart';
import '../config/api_config.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;

class RestaurantPostFoodsScreen extends StatefulWidget {
  final String restaurantId;
  final String email;

  const RestaurantPostFoodsScreen({
    Key? key,
    required this.restaurantId,
    required this.email,
  }) : super(key: key);

  @override
  State<RestaurantPostFoodsScreen> createState() =>
      _RestaurantPostFoodsScreenState();
}

class _RestaurantPostFoodsScreenState extends State<RestaurantPostFoodsScreen> {
  List<XFile> _selectedImages = [];
  final int _maxImages = 5;
  final _formKey = GlobalKey<FormState>();
  final _postNameController = TextEditingController();
  final _postDetailController = TextEditingController();
  final _priceNormalController = TextEditingController();
  final _priceSpecialController = TextEditingController();
  final _postQuantityController = TextEditingController();
  final _savedWasteController = TextEditingController();
  DateTime? _expirationDate;

  // Add these new variables for price selection
  String? _selectedPrice;
  bool _isManualPriceInput = false;

  // Add these new variables for food type selection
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

  int get remainingSlots => _maxImages - _selectedImages.length;

  Future<void> _pickImages() async {
    final ImagePicker picker = ImagePicker();

    if (_selectedImages.length >= _maxImages) {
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

  void _removeImage(int index) {
    setState(() {
      _selectedImages.removeAt(index);
    });
  }

  Future<bool> _uploadImages(int postId) async {
    try {
      for (XFile imageFile in _selectedImages) {
        print(
            'Uploading image: ${imageFile.name} for post_id: $postId'); // เพิ่ม log

        var request = http.MultipartRequest(
          'POST',
          Uri.parse('${ApiConfig.baseUrl}${ApiConfig.postImg}'),
        );

        // Add post_id
        request.fields['post_id'] = postId.toString();

        // Add image file
        if (kIsWeb) {
          var bytes = await imageFile.readAsBytes();
          request.files.add(http.MultipartFile.fromBytes(
            'post_img',
            bytes,
            filename: imageFile.name,
          ));
        } else {
          request.files.add(await http.MultipartFile.fromPath(
            'post_img',
            imageFile.path,
          ));
        }

        var response = await request.send();
        var responseBody = await response.stream.bytesToString();

        print(
            'Image upload response for ${imageFile.name}: $responseBody'); // เพิ่ม log

        if (response.statusCode != 201) {
          // แจ้งเตือน error ที่ได้จาก API
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content:
                  Text('อัปโหลดรูป ${imageFile.name} ไม่สำเร็จ: $responseBody'),
              backgroundColor: Colors.red,
            ),
          );
          print('Failed to upload image: ${imageFile.name}');
          return false;
        }
      }
      return true;
    } catch (e) {
      print('Error uploading images: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('เกิดข้อผิดพลาดในการอัปโหลดรูปภาพ: $e'),
          backgroundColor: Colors.red,
        ),
      );
      return false;
    }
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
            // Updated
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

  // อัปเดตการแสดงผลวันที่และเวลาในรูปแบบ YYYY-MM-DD HH:mm
  String _formatDateTime(DateTime dateTime) {
    String year = dateTime.year.toString().padLeft(4, '0');
    String month = dateTime.month.toString().padLeft(2, '0');
    String day = dateTime.day.toString().padLeft(2, '0');
    String hour = dateTime.hour.toString().padLeft(2, '0');
    String minute = dateTime.minute.toString().padLeft(2, '0');
    return '$year-$month-$day $hour:$minute';
  }

  @override
  void initState() {
    super.initState();
    _fetchFoodTypes();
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

      print('Food types response status: ${response.statusCode}');
      print('Food types response body: ${response.body}');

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
        print('Failed to load food types: ${response.statusCode}');
      }
    } catch (e) {
      setState(() {
        _isLoadingFoodTypes = false;
      });
      print('Error fetching food types: $e');
    }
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
          'โพสต์อาหารลดราคา',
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
              // Updated image selection section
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
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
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
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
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
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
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
                                  child: CircularProgressIndicator(),
                                ),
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
                                  color: Colors.black,
                                  fontSize: 16,
                                ),
                                items: _foodTypes.map((foodType) {
                                  return DropdownMenuItem<String>(
                                    value: foodType['typefood_id'].toString(),
                                    child: Text(
                                      foodType['type_food_name'],
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 14,
                                      ),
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
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'ราคา',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextFormField(
                          controller: _priceNormalController,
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
                              borderSide:
                                  const BorderSide(color: Colors.deepOrange),
                            ),
                            contentPadding: const EdgeInsets.all(16),
                            prefixText: '฿',
                            suffixIcon: PopupMenuButton<String>(
                              icon: const Icon(Icons.arrow_drop_down),
                              onSelected: (String value) {
                                setState(() {
                                  _priceNormalController.text = value;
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
                          'ราคาที่ลด',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextFormField(
                          controller: _priceSpecialController,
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
                              borderSide:
                                  const BorderSide(color: Colors.deepOrange),
                            ),
                            contentPadding: const EdgeInsets.all(16),
                            prefixText: '฿',
                            suffixIcon: PopupMenuButton<String>(
                              icon: const Icon(Icons.arrow_drop_down),
                              onSelected: (String value) {
                                setState(() {
                                  _priceSpecialController.text = value;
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
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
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
                    'โพสต์',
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

  // New method to build image selection section
  Widget _buildImageSection() {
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
              '${_selectedImages.length}/$_maxImages รูป',
              style: TextStyle(
                fontSize: 14,
                color: Colors.grey[600],
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),

        // Image grid display
        if (_selectedImages.isNotEmpty)
          Container(
            height: 120,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              itemCount: _selectedImages.length +
                  (_selectedImages.length < _maxImages ? 1 : 0),
              itemBuilder: (context, index) {
                if (index == _selectedImages.length) {
                  // Add image button
                  return _buildAddImageButton();
                } else {
                  // Display selected image
                  return _buildImageItem(_selectedImages[index], index);
                }
              },
            ),
          )
        else
          // Initial add image button when no images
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

  Widget _buildImageItem(XFile imageFile, int index) {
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
              onTap: () => _removeImage(index),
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
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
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

  // Updated _submitForm method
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

      if (_selectedImages.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('กรุณาเลือกรูปภาพอาหารอย่างน้อย 1 รูป'),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }

      if (_selectedFoodTypeId == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('กรุณาเลือกประเภทอาหาร'),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }

      // Validate restaurant_id before proceeding
      if (widget.restaurantId.isEmpty || widget.restaurantId == '0') {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('ข้อมูลร้านอาหารไม่ถูกต้อง กรุณาเข้าสู่ระบบใหม่'),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }

      try {
        // Show loading dialog
        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (BuildContext context) {
            return const Center(child: CircularProgressIndicator());
          },
        );

        // Step 1: Create restaurant post (without images)
        var request = http.MultipartRequest(
          'POST',
          Uri.parse('${ApiConfig.baseUrl}${ApiConfig.restaurantsPost}'),
        );

        String restaurantIdString = widget.restaurantId.trim();

        request.fields['restaurants_id'] = restaurantIdString;
        request.fields['restaurant_id'] = restaurantIdString;
        request.fields['post_name'] = _postNameController.text.trim();
        request.fields['post_detail'] = _postDetailController.text.trim();
        request.fields['price_normal'] = _priceNormalController.text.trim();
        request.fields['price_special'] = _priceSpecialController.text.trim();
        request.fields['post_quantity'] = _postQuantityController.text.trim();
        request.fields['saved_waste'] = _savedWasteController.text.trim();
        request.fields['expiration_date'] = _expirationDate!.toIso8601String();
        request.fields['typefood_id'] = _selectedFoodTypeId!;

        var response = await request.send();
        var responseBody = await response.stream.bytesToString();

        print('Restaurant post response: $responseBody');

        if (response.statusCode == 201) {
          // Parse response to get post_id
          var responseData = jsonDecode(responseBody);
          int postId = responseData['post_id'];

          // Step 2: Upload images
          bool imagesUploaded = await _uploadImages(postId);

          // ปิด loading dialog ด้วย rootNavigator
          Navigator.of(context, rootNavigator: true).pop();

          if (imagesUploaded) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('โพสต์อาหารและรูปภาพสำเร็จ'),
                backgroundColor: Colors.green,
              ),
            );
            // กลับไปหน้า restaurant_post.dart ด้วย pushReplacement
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
              const SnackBar(
                content:
                    Text('โพสต์อาหารสำเร็จ แต่มีปัญหาในการอัปโหลดรูปภาพบางรูป'),
                backgroundColor: Colors.orange,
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
          }
        } else {
          Navigator.of(context, rootNavigator: true).pop();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('เกิดข้อผิดพลาด: $responseBody'),
              backgroundColor: Colors.red,
            ),
          );
        }
      } catch (e) {
        Navigator.of(context, rootNavigator: true).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('เกิดข้อผิดพลาดในการเชื่อมต่อ: $e'),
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
