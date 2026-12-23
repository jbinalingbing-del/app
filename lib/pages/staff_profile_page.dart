import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../services/supabase_service.dart';

class StaffProfilePage extends StatefulWidget {
  const StaffProfilePage({super.key});

  @override
  State<StaffProfilePage> createState() => _StaffProfilePageState();
}

class _StaffProfilePageState extends State<StaffProfilePage> {
  final ImagePicker _picker = ImagePicker();

  late TextEditingController _nameController;
  late TextEditingController _storeNameController;

  Uint8List? _profileImageBytes;
  bool _isSaving = false;
  String? _nameError;
  String? _storeNameError;

  @override
  void initState() {
    super.initState();
    // I-load ang kasalukuyang detalye ng Staff at tindahan
    _nameController =
        TextEditingController(text: currentStaffProfile['name'] ?? '');
    _storeNameController =
        TextEditingController(text: currentStaffProfile['storeName'] ?? '');
    _profileImageBytes = currentStaffProfile['imageBytes'];

    // I-load mula sa disk cache kung may naka-save na avatar URL (para makita kahit offline)
    final avatarUrl = (currentStaffProfile['avatarUrl'] ?? '') as String;
    if (_profileImageBytes == null && avatarUrl.startsWith('http')) {
      getCachedNetworkImage(avatarUrl).then((bytes) {
        if (bytes != null && mounted) {
          setState(() {
            _profileImageBytes = bytes;
            currentStaffProfile['imageBytes'] = bytes;
          });
        }
      });
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _storeNameController.dispose();
    super.dispose();
  }

  // Pumili ng profile picture ng Staff mula sa gallery
  Future<void> _pickProfileImage() async {
    final picked = await _picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 600,
      maxHeight: 600,
      imageQuality: 85,
    );
    if (picked != null) {
      final bytes = await picked.readAsBytes();
      setState(() {
        _profileImageBytes = bytes;
      });
    }
  }

  // I-save ang na-edit na Staff Profile at pangalan ng tindahan (online o offline)
  Future<void> _saveProfile() async {
    final name = _nameController.text.trim();
    final storeName = _storeNameController.text.trim();

    String? nameErr;
    String? storeErr;
    if (name.isEmpty) {
      nameErr = 'Please enter your full name.';
    }
    if (storeName.isEmpty) {
      storeErr = 'Please enter your Store / Stall name.';
    }

    if (nameErr != null || storeErr != null) {
      setState(() {
        _nameError = nameErr;
        _storeNameError = storeErr;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter your Name and Store / Stall Name.'),
          // Kulay pula para sa error alert
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() {
      _nameError = null;
      _storeNameError = null;
      _isSaving = true;
    });

    String avatarUrl = (currentStaffProfile['avatarUrl'] ?? '') as String;
    final email = (currentStaffProfile['email'] ?? '')
        .toString()
        .trim()
        .toLowerCase();
    final oldStoreName = (currentStaffProfile['storeName'] ?? '').toString();
    bool savedOffline = false;

    try {
      // Kung may bagong napiling photo, i-upload sa Supabase Storage at i-cache sa disk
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
              'store_name': storeName,
              'avatar_url': avatarUrl,
            })
            .eq('email', email)
            .timeout(const Duration(seconds: 4));

        // I-update din ang store_name sa mga paninda kung pinalitan ang pangalan ng tindahan
        if (storeName != oldStoreName) {
          await supabase
              .from('menu_items')
              .update({'store_name': storeName})
              .eq('staff_email', email)
              .timeout(const Duration(seconds: 4));
        }
      }
    } catch (_) {
      // Kung walang WiFi, i-save bilang base64 data URI sa local SQLite para makita pa rin
      savedOffline = true;
      if (_profileImageBytes != null) {
        avatarUrl =
            'data:image/jpeg;base64,${base64Encode(_profileImageBytes!)}';
      }
    }

    // I-update ang local staff profile state (online man o offline)
    currentStaffProfile['name'] = name;
    currentStaffProfile['storeName'] = storeName;
    currentStaffProfile['avatarUrl'] = avatarUrl;
    currentStaffProfile['imageBytes'] = _profileImageBytes;

    // I-update din ang store_name sa local menu cache
    if (storeName != oldStoreName) {
      for (final m in cachedMenuItems) {
        if ((m['staff_email'] ?? '').toString().trim().toLowerCase() ==
            email) {
          m['store_name'] = storeName;
        }
      }
      await saveLocalMenu(cachedMenuItems);
    }

    // I-save sa local_accounts table para hindi mawala kahit mag-logout o hot restart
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
        updatedAcc['store_name'] = storeName;
        updatedAcc['avatar_url'] = avatarUrl;
        await saveLocalAccount(updatedAcc, pendingSync: savedOffline);
      }
    }

    if (!mounted) return;
    setState(() => _isSaving = false);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Staff profile updated successfully!'),
        // Kulay berde para sa success message
        backgroundColor: Colors.green,
      ),
    );
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final avatarUrl = (currentStaffProfile['avatarUrl'] ?? '') as String;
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
      // Puting background ng Staff Profile page
      backgroundColor: Colors.white,
      appBar: AppBar(
        // Warm caramel brown header bar
        backgroundColor: const Color(0xFF9E7356),
        title: const Text('Staff Profile'),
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
                            Icons.storefront,
                            size: 56,
                            // Warm caramel brown para sa default store icon
                            color: Color(0xFF9E7356),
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
                // Warm caramel brown para sa icon
                prefixIcon:
                    const Icon(Icons.person_outline, color: Color(0xFF9E7356)),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(28),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(28),
                  // Warm caramel brown na border katulad ng pill input style
                  borderSide:
                      const BorderSide(color: Color(0xFF9E7356), width: 1.5),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(28),
                  // Warm caramel brown na border kapag active
                  borderSide:
                      const BorderSide(color: Color(0xFF9E7356), width: 2),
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

            // Store / Stall Name input
            TextField(
              controller: _storeNameController,
              onChanged: (_) {
                if (_storeNameError != null) {
                  setState(() => _storeNameError = null);
                }
              },
              decoration: InputDecoration(
                labelText: 'Store / Stall Name',
                errorText: _storeNameError,
                // Kulay pula para sa error message sa ilalim ng field
                errorStyle: const TextStyle(color: Colors.red),
                // Warm caramel brown para sa icon
                prefixIcon: const Icon(Icons.storefront_outlined,
                    color: Color(0xFF9E7356)),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(28),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(28),
                  // Warm caramel brown na border katulad ng pill input style
                  borderSide:
                      const BorderSide(color: Color(0xFF9E7356), width: 1.5),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(28),
                  // Warm caramel brown na border kapag active
                  borderSide:
                      const BorderSide(color: Color(0xFF9E7356), width: 2),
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
            const SizedBox(height: 32),

            // Save Profile Button
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                onPressed: _isSaving ? null : _saveProfile,
                style: ElevatedButton.styleFrom(
                  // Warm caramel brown na background ng Save button
                  backgroundColor: const Color(0xFF9E7356),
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
                          // Kulay puti para sa text ng Save button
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
