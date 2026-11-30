import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

// Dito nakatago ang impormasyon ng kasalukuyang estudyante
// Pwede itong baguhin ng user sa pamamagitan ng Profile Page
Map<String, dynamic> currentStudentProfile = {
  'name': 'Juan Dela Cruz',
  'studentId': '2024-00123',
  'course': 'BSIT 3-A',
  'phone': '09123456789',
  'imageBytes': null as Uint8List?,
};

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  // Tool para sa pagpili ng litrato mula sa gallery
  final ImagePicker _picker = ImagePicker();

  // Mga text controller para hawakan ang nilalaman ng bawat text field
  late TextEditingController _nameController;
  late TextEditingController _studentIdController;
  late TextEditingController _courseController;
  late TextEditingController _phoneController;

  // Dito pansamantalang itinatabi ang napiling litrato habang ine-edit ang profile
  Uint8List? _profileImageBytes;

  @override
  void initState() {
    super.initState();
    // Pagkabukas ng screen, i-load ang existing data papunta sa mga controller
    _nameController = TextEditingController(text: currentStudentProfile['name']);
    _studentIdController = TextEditingController(text: currentStudentProfile['studentId']);
    _courseController = TextEditingController(text: currentStudentProfile['course']);
    _phoneController = TextEditingController(text: currentStudentProfile['phone']);
    _profileImageBytes = currentStudentProfile['imageBytes'];
  }

  @override
  void dispose() {
    // Linisin ang mga controller kapag isinara ang screen para makaiwas sa memory leak
    _nameController.dispose();
    _studentIdController.dispose();
    _courseController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  // Function para magbukas ng gallery at pumili ng profile picture
  Future<void> _pickProfileImage() async {
    final picked = await _picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 500,
      maxHeight: 500,
      imageQuality: 85,
    );

    if (picked != null) {
      final bytes = await picked.readAsBytes();
      setState(() {
        _profileImageBytes = bytes;
      });
    }
  }

  // Function para i-validate at i-save ang binagong profile data
  void _saveProfile() {
    final name = _nameController.text.trim();
    final studentId = _studentIdController.text.trim();
    final course = _courseController.text.trim();
    final phone = _phoneController.text.trim();

    // Tiyakin na may pangalan at student ID bago i-save
    if (name.isEmpty || studentId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Pakilagay ang iyong Pangalan at Student ID'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    // I-update ang global profile map gamit ang mga bagong detalye
    setState(() {
      currentStudentProfile['name'] = name;
      currentStudentProfile['studentId'] = studentId;
      currentStudentProfile['course'] = course;
      currentStudentProfile['phone'] = phone;
      currentStudentProfile['imageBytes'] = _profileImageBytes;
    });

    // Magpakita ng confirmation message na na-save na
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Matagumpay na na-update ang iyong profile!'),
        backgroundColor: Colors.green,
      ),
    );

    // Bumalik sa Menu Page at magpasa ng 'true' para mag-refresh ang UI
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // Header ng profile page
      appBar: AppBar(
        // Background color ng header (orange)
        backgroundColor: Colors.orange,
        title: const Text('Student Profile'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 20.0),
        child: Column(
          children: [
            const SizedBox(height: 10),

            // Profile Picture Section
            Center(
              child: Stack(
                children: [
                  // Bilog na lagayan ng profile picture
                  CircleAvatar(
                    radius: 55,
                    // Light orange na background kapag wala pang avatar photo
                    backgroundColor: Colors.orange.shade100,
                    backgroundImage: _profileImageBytes != null
                        ? MemoryImage(_profileImageBytes!)
                        : null,
                    // Default icon kung wala pang napiling picture
                    child: _profileImageBytes == null
                        ? const Icon(
                            Icons.person,
                            size: 60,
                            // Kulay orange para sa default person icon
                            color: Colors.orange,
                          )
                        : null,
                  ),
                  // Maliit na camera icon button sa ibaba ng bilog
                  Positioned(
                    bottom: 0,
                    right: 0,
                    child: GestureDetector(
                      onTap: _pickProfileImage,
                      child: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          // Kulay orange na bilog para sa camera button
                          color: Colors.orange,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 2),
                        ),
                        child: const Icon(
                          Icons.camera_alt,
                          size: 20,
                          // Kulay puting camera icon
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),

            // Gabay na teksto para sa user
            Text(
              'Tap camera icon to change photo',
              style: TextStyle(
                fontSize: 12,
                color: Colors.grey.shade600,
              ),
            ),
            const SizedBox(height: 28),

            // Text field para sa buong pangalan ng estudyante
            TextField(
              controller: _nameController,
              decoration: InputDecoration(
                labelText: 'Full Name',
                prefixIcon: const Icon(Icons.person_outline, color: Colors.orange),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Colors.orange, width: 2),
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Text field para sa Student ID number
            TextField(
              controller: _studentIdController,
              decoration: InputDecoration(
                labelText: 'Student ID Number',
                prefixIcon: const Icon(Icons.badge_outlined, color: Colors.orange),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Colors.orange, width: 2),
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Text field para sa kurso, taon, at section
            TextField(
              controller: _courseController,
              decoration: InputDecoration(
                labelText: 'Course / Year & Section',
                hintText: 'e.g. BSIT 3-A',
                prefixIcon: const Icon(Icons.school_outlined, color: Colors.orange),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Colors.orange, width: 2),
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Text field para sa contact number
            TextField(
              controller: _phoneController,
              keyboardType: TextInputType.phone,
              decoration: InputDecoration(
                labelText: 'Contact Number',
                hintText: '09123456789',
                prefixIcon: const Icon(Icons.phone_outlined, color: Colors.orange),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Colors.orange, width: 2),
                ),
              ),
            ),
            const SizedBox(height: 32),

            // Button para i-save ang mga binagong impormasyon
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                onPressed: _saveProfile,
                style: ElevatedButton.styleFrom(
                  // Kulay orange na background ng Save button
                  backgroundColor: Colors.orange,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text(
                  'Save Profile',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    // Kulay puti para sa text ng button
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
