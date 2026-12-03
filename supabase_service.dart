import 'dart:typed_data';
import 'package:supabase_flutter/supabase_flutter.dart';

// Global client para madaling ma-access ang Supabase sa kahit anong page
final supabase = Supabase.instance.client;

// Impormasyon ng kasalukuyang naka-login na Staff / Tindahan
Map<String, dynamic> currentStaffProfile = {
  'email': '',
  'name': '',
  'storeName': '',
};

// Function para mag-upload ng picture papunta sa Supabase Storage bucket ('canteengo-images')
// Nagbabalik ito ng public URL para ma-save sa database table
Future<String> uploadImageToSupabase(Uint8List bytes, String folder) async {
  final fileName = '$folder/${DateTime.now().millisecondsSinceEpoch}.jpg';

  await supabase.storage.from('canteengo-images').uploadBinary(
        fileName,
        bytes,
        fileOptions: const FileOptions(
          contentType: 'image/jpeg',
          upsert: true,
        ),
      );

  return supabase.storage.from('canteengo-images').getPublicUrl(fileName);
}
