import 'dart:io';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:http/http.dart' as http;
import 'package:uuid/uuid.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

// Cloudinary Constants (From your React Native code)
const String CLOUD_NAME = 'douaxb1k6';
const String UPLOAD_PRESET = 'Dripify';

// Mapping of Categories to Subcategories
const Map<String, List<String>> SUBCATEGORIES = {
  'Upper': ['Polo', 'T-Shirt', 'Dress Shirt'],
  'Bottom': ['Jeans', 'Dress Pants', 'Shorts', 'Trousers'],
  'Suits': ['Mens', 'Womans'],
  'Shoes': ['Slippers', 'Casual Shoes', 'Dress Shoes', 'Joggers'],
  'Accessories': ['Hats', 'Rings', 'Watches'],
};

class AddProductScreen extends StatefulWidget {
  const AddProductScreen({super.key});

  @override
  State<AddProductScreen> createState() => _AddProductScreenState();
}

class _AddProductScreenState extends State<AddProductScreen> {
  // --- State Variables ---
  File? _imageFile;
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _descController = TextEditingController();
  final TextEditingController _priceController = TextEditingController();
  final TextEditingController _stockController = TextEditingController(text: '1');

  String _selectedCategory = 'Upper';
  String _selectedSubCategory = 'Polo';

  bool _isUploading = false;
  Map<String, String> _sellerInfo = {'name': '', 'uid': ''};

  final ImagePicker _picker = ImagePicker();

  @override
  void initState() {
    super.initState();
    _fetchSellerInfo();
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descController.dispose();
    _priceController.dispose();
    _stockController.dispose();
    super.dispose();
  }

  // --- Logic ---

  Future<void> _fetchSellerInfo() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      try {
        final docSnap = await FirebaseFirestore.instance.collection('users').doc(user.uid).get();
        if (docSnap.exists) {
          final data = docSnap.data();
          setState(() {
            _sellerInfo = {
              'name': data?['name'] ?? '',
              'uid': user.uid,
            };
          });
        } else {
          setState(() {
            _sellerInfo = {'name': '', 'uid': user.uid};
          });
        }
      } catch (e) {
        print('Error fetching seller info: $e');
      }
    }
  }

  Future<void> _pickImage() async {
    try {
      final XFile? pickedFile = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1080,
        maxHeight: 1080,
        imageQuality: 70,
      );
      if (pickedFile != null) {
        setState(() {
          _imageFile = File(pickedFile.path);
        });
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error picking image: $e')),
      );
    }
  }

  Future<String?> _uploadToCloudinary(File image) async {
    try {
      final url = Uri.parse('https://api.cloudinary.com/v1_1/$CLOUD_NAME/image/upload');
      final request = http.MultipartRequest('POST', url)
        ..fields['upload_preset'] = UPLOAD_PRESET
        ..files.add(await http.MultipartFile.fromPath('file', image.path));

      final response = await request.send();

      if (response.statusCode == 200) {
        final responseData = await response.stream.toBytes();
        final responseString = String.fromCharCodes(responseData);
        final jsonMap = jsonDecode(responseString);
        return jsonMap['secure_url'];
      } else {
        print('Cloudinary upload failed: ${response.statusCode}');
        return null;
      }
    } catch (e) {
      print('Cloudinary error: $e');
      return null;
    }
  }

  Future<void> _handleSubmit() async {
    // 1. Validation
    if (_titleController.text.trim().isEmpty ||
        _descController.text.trim().isEmpty ||
        _priceController.text.trim().isEmpty ||
        _stockController.text.trim().isEmpty ||
        _imageFile == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('All fields including image are required.')),
      );
      return;
    }

    final price = double.tryParse(_priceController.text);
    if (price == null || price <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Price must be a positive number.')),
      );
      return;
    }

    final stock = int.tryParse(_stockController.text);
    if (stock == null || stock < 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Stock must be zero or greater.')),
      );
      return;
    }

    if (_sellerInfo['uid']!.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Seller info not loaded. Check internet or login.')),
      );
      return;
    }

    // 2. Upload Logic
    setState(() => _isUploading = true);

    try {
      // Upload Image
      final imageUrl = await _uploadToCloudinary(_imageFile!);
      if (imageUrl == null) throw Exception('Image upload failed');

      // Generate ID
      final productId = const Uuid().v4();

      // Write to Firestore
      await FirebaseFirestore.instance.collection('products').doc(productId).set({
        'title': _titleController.text.trim(),
        'description': _descController.text.trim(),
        'price': price,
        'currency': 'USD',
        'category': _selectedCategory,
        'subCategory': _selectedSubCategory,
        'imageUrl': imageUrl,
        'sellerId': _sellerInfo['uid'],
        'sellerName': _sellerInfo['name'],
        'stock': stock,
        'isActive': stock > 0,
        'ratingAvg': 0,
        'ratingCount': 0,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });

      if (!mounted) return;
      Alert(context, 'Success', 'Product listed for sale.');

      // Clear form or go back
      Navigator.of(context).pop();

    } catch (e) {
      if (!mounted) return;
      Alert(context, 'Failed', e.toString());
    } finally {
      if (mounted) setState(() => _isUploading = false);
    }
  }

  void Alert(BuildContext context, String title, String message) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('OK'))
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text('Add Item for Sale', style: TextStyle(color: Colors.black, fontWeight: FontWeight.w600)),
        backgroundColor: Colors.white,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.black),
        centerTitle: true,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // --- Image Picker ---
              GestureDetector(
                onTap: _pickImage,
                child: Container(
                  height: 180,
                  decoration: BoxDecoration(
                    color: const Color(0xfff0f0f0),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.grey.shade300),
                  ),
                  child: _imageFile != null
                      ? ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.file(_imageFile!, fit: BoxFit.cover),
                  )
                      : const Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.camera_alt, color: Colors.grey, size: 40),
                      SizedBox(height: 8),
                      Text('Pick Image', style: TextStyle(color: Color(0xff555555))),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),

              // --- Title ---
              _buildInput(_titleController, 'Title'),

              // --- Description ---
              _buildInput(_descController, 'Description', maxLines: 3),

              // --- Category & Subcategory ---
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Category Dropdown
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Padding(
                          padding: EdgeInsets.only(bottom: 4.0),
                          child: Text('Category', style: TextStyle(fontWeight: FontWeight.w500)),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          decoration: BoxDecoration(
                            border: Border.all(color: const Color(0xffcccccc)),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<String>(
                              value: _selectedCategory,
                              isExpanded: true,
                              items: SUBCATEGORIES.keys.map((String value) {
                                return DropdownMenuItem<String>(
                                  value: value,
                                  child: Text(value),
                                );
                              }).toList(),
                              onChanged: (newValue) {
                                setState(() {
                                  _selectedCategory = newValue!;
                                  _selectedSubCategory = SUBCATEGORIES[newValue]!.first;
                                });
                              },
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 16),

                  // Subcategory Dropdown
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Padding(
                          padding: EdgeInsets.only(bottom: 4.0),
                          child: Text('Subcategory', style: TextStyle(fontWeight: FontWeight.w500)),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          decoration: BoxDecoration(
                            border: Border.all(color: const Color(0xffcccccc)),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<String>(
                              value: _selectedSubCategory,
                              isExpanded: true,
                              items: SUBCATEGORIES[_selectedCategory]!.map((String value) {
                                return DropdownMenuItem<String>(
                                  value: value,
                                  child: Text(value),
                                );
                              }).toList(),
                              onChanged: (newValue) {
                                setState(() {
                                  _selectedSubCategory = newValue!;
                                });
                              },
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // --- Price ---
              const Padding(
                padding: EdgeInsets.only(bottom: 4.0),
                child: Text('Price', style: TextStyle(fontWeight: FontWeight.w500)),
              ),
              TextField(
                controller: _priceController,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  hintText: 'e.g., 49.99',
                  hintStyle: const TextStyle(color: Colors.grey),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Color(0xffcccccc))),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                ),
              ),
              const SizedBox(height: 16),

              // --- Stock ---
              const Padding(
                padding: EdgeInsets.only(bottom: 4.0),
                child: Text('Stock', style: TextStyle(fontWeight: FontWeight.w500)),
              ),
              TextField(
                controller: _stockController,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  hintText: 'e.g., 5',
                  hintStyle: const TextStyle(color: Colors.grey),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Color(0xffcccccc))),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                ),
              ),
              const SizedBox(height: 24),

              // --- Submit Button ---
              SizedBox(
                height: 50,
                child: ElevatedButton(
                  onPressed: _isUploading ? null : _handleSubmit,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xff00b05b),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  child: _isUploading
                      ? const CircularProgressIndicator(color: Colors.white)
                      : const Text('List Product', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: Colors.white)),
                ),
              ),
              const SizedBox(height: 40),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildInput(TextEditingController controller, String placeholder, {int maxLines = 1}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16.0),
      child: TextField(
        controller: controller,
        maxLines: maxLines,
        decoration: InputDecoration(
          hintText: placeholder,
          hintStyle: const TextStyle(color: Colors.grey),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: const BorderSide(color: Color(0xffcccccc)),
          ),
          contentPadding: const EdgeInsets.all(12),
        ),
      ),
    );
  }
}