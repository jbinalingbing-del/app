import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../services/supabase_service.dart';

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
  String? _nameError;
  String? _studentIdError;

  @override
  void initState() {
    super.initState();
    // Pagkabukas ng screen, i-load ang existing data papunta sa mga controller
    _nameController = TextEditingController(text: currentStudentProfile['name'] ?? '');
    _studentIdController = TextEditingController(text: currentStudentProfile['studentId'] ?? '');
    _courseController = TextEditingController(text: currentStudentProfile['course'] ?? '');
    _phoneController = TextEditingController(text: currentStudentProfile['phone'] ?? '');
    _profileImageBytes = currentStudentProfile['imageBytes'];

    // I-load mula sa disk cache kung may naka-save na avatar URL (para makita kahit offline)
    final avatarUrl = (currentStudentProfile['avatarUrl'] ?? '') as String;
    if (_profileImageBytes == null && avatarUrl.startsWith('http')) {
      getCachedNetworkImage(avatarUrl).then((bytes) {
        if (bytes != null && mounted) {
          setState(() {
            _profileImageBytes = bytes;
            currentStudentProfile['imageBytes'] = bytes;
          });
        }
      });
    }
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

    String? nameErr;
    String? studentIdErr;

    if (name.isEmpty) {
      nameErr = 'Please enter your name.';
    }
    if (studentId.isEmpty) {
      studentIdErr = 'Please enter your Student ID.';
    }

    if (nameErr != null || studentIdErr != null) {
      setState(() {
        _nameError = nameErr;
        _studentIdError = studentIdErr;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter your Name and Student ID.'),
          // Kulay pula para sa error alert
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() {
      _nameError = null;
      _studentIdError = null;
      _isSaving = true;
    });

    String avatarUrl = (currentStudentProfile['avatarUrl'] ?? '') as String;
    final email = (currentStudentProfile['email'] ?? '')
        .toString()
        .trim()
        .toLowerCase();
    bool savedOffline = false;

    try {
      // Kung may bagong napiling photo, i-upload muna sa Supabase Storage at i-cache sa disk
      if (_profileImageBytes != null) {
        avatarUrl = await uploadImageToSupabase(_profileImageBytes!, 'profiles')
            .timeout(const Duration(seconds: 8));
        await cacheNetworkImageBytes(avatarUrl, _profileImageBytes!);
      }

      if (email.isNotEmpty) {
        await supabase
            .from('accounts')
            .update({
              'name': name,
              'student_id': studentId,
              'course': course,
              'phone': phone,
              'avatar_url': avatarUrl,
            })
            .eq('email', email)
            .timeout(const Duration(seconds: 4));
      }
    } catch (_) {
      // Kung walang WiFi, i-save bilang base64 data URI sa local SQLite para makita pa rin
      savedOffline = true;
      if (_profileImageBytes != null) {
        avatarUrl = 'data:image/jpeg;base64,${base64Encode(_profileImageBytes!)}';
      }
    }

    // I-update ang local profile state (online man o offline)
    currentStudentProfile['name'] = name;
    currentStudentProfile['studentId'] = studentId;
    currentStudentProfile['course'] = course;
    currentStudentProfile['phone'] = phone;
    currentStudentProfile['avatarUrl'] = avatarUrl;
    currentStudentProfile['imageBytes'] = _profileImageBytes;

    // I-save din sa local_accounts table para hindi mawala kahit mag-logout o hot restart
    if (email.isNotEmpty) {
      final accounts = await getLocalAccounts();
      final existing = accounts.cast<Map<String, dynamic>?>().firstWhere(
            (a) =>
                a != null &&
                (a['email'] ?? '').toString().trim().toLowerCase() == email,
            orElse: () => null,
          );
      if (existing != null) {
        final updatedAcc = Map<String, dynamic>.from(existing);
        updatedAcc['name'] = name;
        updatedAcc['student_id'] = studentId;
        updatedAcc['course'] = course;
        updatedAcc['phone'] = phone;
        updatedAcc['avatar_url'] = avatarUrl;
        await saveLocalAccount(updatedAcc, pendingSync: savedOffline);
      }
    }

    if (!mounted) return;
    setState(() => _isSaving = false);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Your profile has been updated successfully!'),
        // Kulay berde para sa success message
        backgroundColor: Colors.green,
      ),
    );
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final avatarUrl = (currentStudentProfile['avatarUrl'] ?? '') as String;
    ImageProvider? avatarProvider;
    if (_profileImageBytes != null) {
      avatarProvider = MemoryImage(_profileImageBytes!);
    } else if (avatarUrl.startsWith('data:image')) {
      try {
        avatarProvider = MemoryImage(base64Decode(avatarUrl.split(',').last));
      } catch (_) {}
    } else if (avatarUrl.isNotEmpty) {
      avatarProvider = NetworkImage(avatarUrl);
    }

    return Scaffold(
      backgroundColor: Colors.white,
      // Header ng profile page
      appBar: AppBar(
        // Warm caramel brown header bar
        backgroundColor: const Color.fromARGB(255, 175, 131, 102),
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
                    // Soft warm cream na background kapag wala pang avatar photo
                    backgroundColor: const Color(0xFFF3EAE3),
                    backgroundImage: avatarProvider,
                    child: avatarProvider == null
                        ? const Icon(
                            Icons.person,
                            size: 60,
                            // Warm caramel brown para sa default person icon
                            color: Color.fromARGB(255, 184, 147, 123),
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
                          // Warm caramel brown na bilog para sa camera button
                          color: const Color(0xFF9E7356),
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
              onChanged: (_) {
                if (_nameError != null) setState(() => _nameError = null);
              },
              decoration: InputDecoration(
                labelText: 'Full Name',
                errorText: _nameError,
                // Kulay pula para sa error message sa ilalim ng field
                errorStyle: const TextStyle(color: Colors.red),
                // Kulay brown para sa icon
                prefixIcon: const Icon(Icons.person_outline, color: Color(0xFF9E7356)),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(28),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(28),
                  // Kulay brown na border kapag active
                  borderSide: const BorderSide(color: Color(0xFF9E7356), width: 2),
                ),
                errorBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(28),
                  // Kulay pulang border kapag kulang ang input
                  borderSide: const BorderSide(color: Colors.red, width: 1.5),
                ),
                focusedErrorBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(28),
                  // Kulay pulang border kapag active at may error
                  borderSide: const BorderSide(color: Colors.red, width: 2),
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Student ID Number input
            TextField(
              controller: _studentIdController,
              onChanged: (_) {
                if (_studentIdError != null) {
                  setState(() => _studentIdError = null);
                }
              },
              decoration: InputDecoration(
                labelText: 'Student ID Number',
                errorText: _studentIdError,
                // Kulay pula para sa error message sa ilalim ng field
                errorStyle: const TextStyle(color: Colors.red),
                // Kulay brown para sa icon
                prefixIcon: const Icon(Icons.badge_outlined, color: Color.fromARGB(255, 233, 183, 150)),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(28),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(28),
                  // Kulay brown na border kapag active
                  borderSide: const BorderSide(color: Color.fromARGB(255, 221, 183, 157), width: 2),
                ),
                errorBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(28),
                  // Kulay pulang border kapag kulang ang input
                  borderSide: const BorderSide(color: Colors.red, width: 1.5),
                ),
                focusedErrorBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(28),
                  // Kulay pulang border kapag active at may error
                  borderSide: const BorderSide(color: Colors.red, width: 2),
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
                // Kulay brown para sa icon
                prefixIcon: const Icon(Icons.school_outlined, color: Color.fromARGB(255, 252, 206, 175)),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(28),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(28),
                  // Kulay brown na border kapag active
                  borderSide: const BorderSide(color: Color.fromARGB(255, 206, 169, 144), width: 2),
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
                // Kulay brown para sa icon
                prefixIcon: const Icon(Icons.phone_outlined, color: Color.fromARGB(255, 206, 167, 142)),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(28),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(28),
                  // Kulay brown na border kapag active
                  borderSide: const BorderSide(color: Color.fromARGB(255, 209, 167, 139), width: 2),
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
                  // Kulay brown na background ng Save button
                  backgroundColor: const Color.fromARGB(255, 224, 186, 160),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(28),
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
