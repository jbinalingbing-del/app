import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'supabase_service.dart';

// Dito nakatago ang impormasyon ng kasalukuyang naka-login na estudyante
Map<String, dynamic> currentStudentProfile = {
  'email': 'student@gbox.edu.ph',
  'name': 'JAJA',
  'studentId': '2024-00123',
  'course': 'ACT - 2A',
  'phone': '09123456789',
  'avatarUrl': '',
  'imageBytes': null as Uint8List?,
};

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  final ImagePicker _picker = ImagePicker();

  late TextEditingController _nameController;
  late TextEditingController _studentIdController;
  late TextEditingController _courseController;
  late TextEditingController _phoneController;

  Uint8List? _profileImageBytes;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    // Pagkabukas ng screen, i-load ang existing data papunta sa mga controller
    _nameController = TextEditingController(text: currentStudentProfile['name'] ?? '');
    _studentIdController = TextEditingController(text: currentStudentProfile['studentId'] ?? '');
    _courseController = TextEditingController(text: currentStudentProfile['course'] ?? '');
    _phoneController = TextEditingController(text: currentStudentProfile['phone'] ?? '');
    _profileImageBytes = currentStudentProfile['imageBytes'];
  }

  @override
  void dispose() {
    _nameController.dispose();
    _studentIdController.dispose();
    _courseController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  // Pumili ng profile picture mula sa gallery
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

  // I-save ang profile papunta sa Supabase
  Future<void> _saveProfile() async {
    final name = _nameController.text.trim();
    final studentId = _studentIdController.text.trim();
    final course = _courseController.text.trim();
    final phone = _phoneController.text.trim();

    if (name.isEmpty || studentId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Pakilagay ang iyong Pangalan at Student ID'),
          // Kulay pula para sa error alert
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() => _isSaving = true);

    try {
      String avatarUrl = (currentStudentProfile['avatarUrl'] ?? '') as String;

      // Kung may bagong napiling photo, i-upload muna sa Supabase Storage
      if (_profileImageBytes != null) {
        avatarUrl = await uploadImageToSupabase(_profileImageBytes!, 'profiles');
      }

      final email = (currentStudentProfile['email'] ?? '') as String;
      if (email.isNotEmpty) {
        await supabase.from('accounts').update({
          'name': name,
          'student_id': studentId,
          'course': course,
          'phone': phone,
          'avatar_url': avatarUrl,
        }).eq('email', email);
      }

      // I-update ang local profile state pagkatapos ma-save sa database
      currentStudentProfile['name'] = name;
      currentStudentProfile['studentId'] = studentId;
      currentStudentProfile['course'] = course;
      currentStudentProfile['phone'] = phone;
      currentStudentProfile['avatarUrl'] = avatarUrl;
      currentStudentProfile['imageBytes'] = _profileImageBytes;

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Matagumpay na na-update ang iyong profile!'),
          // Kulay berde para sa success message
          backgroundColor: Colors.green,
        ),
      );
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Hindi ma-save ang profile: $e'),
          // Kulay pula kapag nag-error ang upload o database update
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final avatarUrl = (currentStudentProfile['avatarUrl'] ?? '') as String;
    ImageProvider? avatarProvider;
    if (_profileImageBytes != null) {
      avatarProvider = MemoryImage(_profileImageBytes!);
    } else if (avatarUrl.isNotEmpty) {
      avatarProvider = NetworkImage(avatarUrl);
    }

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
                  CircleAvatar(
                    radius: 55,
                    // Light orange na background kapag wala pang avatar photo
                    backgroundColor: Colors.orange.shade100,
                    backgroundImage: avatarProvider,
                    child: avatarProvider == null
                        ? const Icon(
                            Icons.person,
                            size: 60,
                            // Kulay orange para sa default person icon
                            color: Colors.orange,
                          )
                        : null,
                  ),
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
                          // Kulay puting border sa paligid ng camera button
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

            Text(
              'Tap camera icon to change photo',
              style: TextStyle(
                fontSize: 12,
                // Kulay abo para sa helper text
                color: Colors.grey.shade600,
              ),
            ),
            const SizedBox(height: 28),

            // Full Name input
            TextField(
              controller: _nameController,
              decoration: InputDecoration(
                labelText: 'Full Name',
                // Kulay orange para sa icon
                prefixIcon: const Icon(Icons.person_outline, color: Colors.orange),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  // Kulay orange na border kapag active
                  borderSide: const BorderSide(color: Colors.orange, width: 2),
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Student ID Number input
            TextField(
              controller: _studentIdController,
              decoration: InputDecoration(
                labelText: 'Student ID Number',
                // Kulay orange para sa icon
                prefixIcon: const Icon(Icons.badge_outlined, color: Colors.orange),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  // Kulay orange na border kapag active
                  borderSide: const BorderSide(color: Colors.orange, width: 2),
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Course / Year & Section input
            TextField(
              controller: _courseController,
              decoration: InputDecoration(
                labelText: 'Course / Year & Section',
                hintText: 'e.g. ACT - 2A',
                // Kulay orange para sa icon
                prefixIcon: const Icon(Icons.school_outlined, color: Colors.orange),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  // Kulay orange na border kapag active
                  borderSide: const BorderSide(color: Colors.orange, width: 2),
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Contact Number input
            TextField(
              controller: _phoneController,
              keyboardType: TextInputType.phone,
              decoration: InputDecoration(
                labelText: 'Contact Number',
                hintText: '09123456789',
                // Kulay orange para sa icon
                prefixIcon: const Icon(Icons.phone_outlined, color: Colors.orange),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  // Kulay orange na border kapag active
                  borderSide: const BorderSide(color: Colors.orange, width: 2),
                ),
              ),
            ),
            const SizedBox(height: 32),

            // Save Profile Button
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                onPressed: _isSaving ? null : _saveProfile,
                style: ElevatedButton.styleFrom(
                  // Kulay orange na background ng Save button
                  backgroundColor: Colors.orange,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: _isSaving
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          // Kulay puting spinner habang nagse-save
                          color: Colors.white,
                          strokeWidth: 2.5,
                        ),
                      )
                    : const Text(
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
