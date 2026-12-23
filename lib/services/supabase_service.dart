import 'dart:convert';
import 'dart:io' show Directory, File, HttpClient, Platform;
import 'package:flutter/foundation.dart' show consolidateHttpClientResponseBytes, kIsWeb, Uint8List;
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart' show getDatabasesPath;
import 'package:supabase_flutter/supabase_flutter.dart';
import 'local_db.dart';

// Global client para madaling ma-access ang Supabase sa kahit anong page
SupabaseClient get supabase => Supabase.instance.client;

// Future para masiguradong tapos na ang startup init bago tumawag sa Supabase/SQLite
Future<void>? appInitFuture;

Future<void> ensureAppInitialized() async {
  if (appInitFuture != null) {
    await appInitFuture;
  }
}

// Gumamit ng totoong SQLite sa Android/iOS/macOS, at shared_preferences fallback sa Web/Windows
bool get _useSqlite =>
    !kIsWeb && (Platform.isAndroid || Platform.isIOS || Platform.isMacOS);

// Impormasyon ng kasalukuyang naka-login na Staff / Tindahan
Map<String, dynamic> currentStaffProfile = {
  'email': '',
  'name': '',
  'storeName': '',
  'avatarUrl': '',
  'imageBytes': null as Uint8List?,
};

// In-memory cache para instant mag-display ang screens kahit walang WiFi
List<Map<String, dynamic>> cachedMenuItems = [];
List<Map<String, dynamic>> cachedStudentOrders = [];
List<Map<String, dynamic>> cachedStaffOrders = [];
final Set<dynamic> globalPendingDeletedOrderIds = {};
final Map<String, Uint8List> _memoryImageCache = {};
bool _isSyncingPending = false;

// Local storage fallback keys (para sa Chrome / Windows)
const String _kMenuKey = 'offline_menu_items';
const String _kStudentOrdersKey = 'offline_student_orders';
const String _kStaffOrdersKey = 'offline_staff_orders';
const String _kAccountsKey = 'offline_accounts';
const String _kPendingAccountsKey = 'pending_sync_accounts';
const String _kPendingOrdersKey = 'pending_sync_orders';

// I-load ang mga naka-save sa SQLite (o local storage) pagkabukas ng app
Future<void> initOfflineCache() async {
  try {
    if (_useSqlite) {
      cachedMenuItems = await LocalDb.getMenu();
      cachedStudentOrders = await LocalDb.getOrders();
      cachedStaffOrders = List<Map<String, dynamic>>.from(cachedStudentOrders);
      return;
    }

    final prefs = await SharedPreferences.getInstance();

    final menuJson = prefs.getString(_kMenuKey);
    if (menuJson != null && menuJson.isNotEmpty) {
      cachedMenuItems = List<Map<String, dynamic>>.from(jsonDecode(menuJson));
    }

    final studentOrdersJson = prefs.getString(_kStudentOrdersKey);
    if (studentOrdersJson != null && studentOrdersJson.isNotEmpty) {
      cachedStudentOrders =
          List<Map<String, dynamic>>.from(jsonDecode(studentOrdersJson));
    }

    final staffOrdersJson = prefs.getString(_kStaffOrdersKey);
    if (staffOrdersJson != null && staffOrdersJson.isNotEmpty) {
      cachedStaffOrders =
          List<Map<String, dynamic>>.from(jsonDecode(staffOrdersJson));
    }
  } catch (_) {}
}

// I-refresh ang in-memory caches mula sa local DB kapag nag-logout (hindi binubura ang offline data)
Future<void> clearOrderCaches() async {
  try {
    if (_useSqlite) {
      final all = await LocalDb.getOrders();
      cachedStudentOrders = List<Map<String, dynamic>>.from(all);
      cachedStaffOrders = List<Map<String, dynamic>>.from(all);
    }
  } catch (_) {}
}

// I-save sa SQLite / local storage ang menu items
Future<void> saveLocalMenu(
  List<Map<String, dynamic>> items, {
  bool preserveOffline = false,
}) async {
  List<Map<String, dynamic>> merged = List<Map<String, dynamic>>.from(items);
  if (preserveOffline) {
    final remoteIds = merged.map((m) => m['id']).toSet();
    final offlineOnly = cachedMenuItems.where((m) {
      final id = m['id'];
      return id is int && id >= 1000000000000 && !remoteIds.contains(id);
    });
    merged.addAll(offlineOnly);
  }
  cachedMenuItems = merged;
  try {
    if (_useSqlite) {
      await LocalDb.saveMenu(merged);
      return;
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kMenuKey, jsonEncode(merged));
  } catch (_) {}
}

// I-save sa SQLite / local storage ang orders ng student (pinapanatili ang pending offline orders)
Future<void> saveLocalStudentOrders(List<Map<String, dynamic>> items) async {
  try {
    if (_useSqlite) {
      await LocalDb.saveSyncedOrders(items);
      final all = await LocalDb.getOrders();
      cachedStudentOrders = all;
      cachedStaffOrders = List<Map<String, dynamic>>.from(all);
      return;
    }
    cachedStudentOrders = items;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kStudentOrdersKey, jsonEncode(items));
  } catch (_) {}
}

// I-save sa SQLite / local storage ang orders ng staff (pinapanatili ang pending offline orders)
Future<void> saveLocalStaffOrders(List<Map<String, dynamic>> items) async {
  try {
    if (_useSqlite) {
      await LocalDb.saveSyncedOrders(items);
      final all = await LocalDb.getOrders();
      cachedStaffOrders = all;
      cachedStudentOrders = List<Map<String, dynamic>>.from(all);
      return;
    }
    cachedStaffOrders = items;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kStaffOrdersKey, jsonEncode(items));
  } catch (_) {}
}

// Kunin ang lahat ng locally saved accounts para gumana ang Login kahit walang WiFi
Future<List<Map<String, dynamic>>> getLocalAccounts() async {
  try {
    if (_useSqlite) {
      return await LocalDb.getAccounts();
    }
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_kAccountsKey);
    if (raw == null || raw.isEmpty) return [];
    return List<Map<String, dynamic>>.from(jsonDecode(raw));
  } catch (_) {
    return [];
  }
}

// I-save ang account sa SQLite / local storage (at sa pending sync kung offline)
Future<void> saveLocalAccount(
  Map<String, dynamic> account, {
  bool pendingSync = false,
}) async {
  try {
    if (_useSqlite) {
      await LocalDb.saveAccount(account, pendingSync: pendingSync);
      return;
    }

    final prefs = await SharedPreferences.getInstance();
    final accounts = await getLocalAccounts();
    final email = (account['email'] ?? '').toString().toLowerCase();

    accounts.removeWhere(
      (a) => (a['email'] ?? '').toString().toLowerCase() == email,
    );
    accounts.add(account);
    await prefs.setString(_kAccountsKey, jsonEncode(accounts));

    if (pendingSync) {
      final pendingRaw = prefs.getString(_kPendingAccountsKey);
      final pendingList = (pendingRaw != null && pendingRaw.isNotEmpty)
          ? List<Map<String, dynamic>>.from(jsonDecode(pendingRaw))
          : <Map<String, dynamic>>[];

      pendingList.removeWhere(
        (a) => (a['email'] ?? '').toString().toLowerCase() == email,
      );
      pendingList.add(account);
      await prefs.setString(_kPendingAccountsKey, jsonEncode(pendingList));
    }
  } catch (_) {}
}

// I-save ang order sa offline queue kung walang WiFi habang nag-oorder
Future<void> savePendingOrder(Map<String, dynamic> order) async {
  try {
    if (_useSqlite) {
      await LocalDb.addPendingOrder(order);
      return;
    }
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_kPendingOrdersKey);
    final pendingList = (raw != null && raw.isNotEmpty)
        ? List<Map<String, dynamic>>.from(jsonDecode(raw))
        : <Map<String, dynamic>>[];
    pendingList.add(order);
    await prefs.setString(_kPendingOrdersKey, jsonEncode(pendingList));
  } catch (_) {}
}

// Auto-sync ng lahat ng offline-created accounts, orders, at menu items pag bumalik na ang WiFi
Future<void> syncPendingData() async {
  if (_isSyncingPending) return;
  _isSyncingPending = true;
  try {
    if (_useSqlite) {
      // 1. Sync pending accounts mula sa SQLite
      final pendingAccs = await LocalDb.getPendingAccounts();
      for (final acc in pendingAccs) {
        try {
          final email = (acc['email'] ?? '').toString().toLowerCase();
          final existing = await supabase
              .from('accounts')
              .select('id')
              .eq('email', email)
              .maybeSingle();
          if (existing == null) {
            await supabase.from('accounts').insert({
              'role': acc['role'],
              'name': acc['name'],
              'store_name': acc['store_name'],
              'student_id': acc['student_id'],
              'course': acc['course'],
              'phone': acc['phone'],
              'email': acc['email'],
              'password': acc['password'],
              'avatar_url': acc['avatar_url'],
            });
          }
          await LocalDb.markAccountSynced(email);
        } catch (_) {}
      }

      // 2. Sync pending orders mula sa SQLite
      final pendingOrds = await LocalDb.getPendingOrders();
      for (final ord in pendingOrds) {
        try {
          final customerEmail =
              (ord['customer_email'] ?? '').toString().trim().toLowerCase();
          final foodName = (ord['food_name'] ?? '').toString();
          final staffEmail =
              (ord['staff_email'] ?? '').toString().trim().toLowerCase();
          final qty = (ord['quantity'] ?? 1) as int;
          final price = (ord['price'] ?? 0) as int;

          final existingOrder = await supabase
              .from('orders')
              .select()
              .eq('customer_email', customerEmail)
              .eq('food_name', foodName)
              .eq('staff_email', staffEmail)
              .inFilter('status', ['Queue', 'Pending'])
              .maybeSingle();

          if (existingOrder != null) {
            final newQty = (existingOrder['quantity'] as int) + qty;
            await supabase.from('orders').update({
              'quantity': newQty,
              'total': newQty * price,
            }).eq('id', existingOrder['id']);
          } else {
            await supabase.from('orders').insert({
              'food_name': foodName,
              'price': price,
              'quantity': qty,
              'total': ord['total'],
              'status': ord['status'] ?? 'Queue',
              'image_url': ord['image_url'] ?? '',
              'customer_name': ord['customer_name'] ?? 'Student',
              'customer_email': customerEmail,
              'student_id': ord['student_id'] ?? '',
              'course': ord['course'] ?? '',
              'staff_email': staffEmail,
              'store_name': ord['store_name'] ?? '',
            });
          }
          await LocalDb.deletePendingOrder(ord['local_id'] as int);
        } catch (_) {}
      }

      // 3. Sync offline-added menu items (id >= 1000000000000) papunta sa Supabase
      final localMenu = await LocalDb.getMenu();
      for (final item in localMenu) {
        final id = item['id'];
        if (id is! int || id < 1000000000000) continue;
        try {
          String imageUrl = (item['image_url'] ?? '').toString();
          Uint8List? decodedBytes;
          if (imageUrl.startsWith('data:image')) {
            decodedBytes = base64Decode(imageUrl.split(',').last);
            imageUrl = await uploadImageToSupabase(decodedBytes, 'menu')
                .timeout(const Duration(seconds: 12));
            await cacheNetworkImageBytes(imageUrl, decodedBytes);
          }
          final inserted = await supabase
              .from('menu_items')
              .insert({
                'name': item['name'],
                'description': item['description'] ?? '',
                'price': item['price'] ?? 0,
                'image_url': imageUrl,
                'is_available': item['is_available'] ?? true,
                'staff_email':
                    (item['staff_email'] ?? '').toString().trim().toLowerCase(),
                'store_name': item['store_name'] ?? '',
              })
              .select()
              .single()
              .timeout(const Duration(seconds: 5));
          await LocalDb.replaceMenuItem(id, Map<String, dynamic>.from(inserted));
        } catch (_) {}
      }

      cachedMenuItems = await LocalDb.getMenu();
      cachedStudentOrders = await LocalDb.getOrders();
      cachedStaffOrders = List<Map<String, dynamic>>.from(cachedStudentOrders);
      return;
    }

    // Fallback para sa Web/Windows gamit ang SharedPreferences
    final prefs = await SharedPreferences.getInstance();

    final pendingAccRaw = prefs.getString(_kPendingAccountsKey);
    if (pendingAccRaw != null && pendingAccRaw.isNotEmpty) {
      final pendingAccs =
          List<Map<String, dynamic>>.from(jsonDecode(pendingAccRaw));
      final remainingAccs = <Map<String, dynamic>>[];

      for (final acc in pendingAccs) {
        try {
          final email = (acc['email'] ?? '').toString().toLowerCase();
          final existing = await supabase
              .from('accounts')
              .select('id')
              .eq('email', email)
              .maybeSingle();
          if (existing == null) {
            await supabase.from('accounts').insert(acc);
          }
        } catch (_) {
          remainingAccs.add(acc);
        }
      }

      await prefs.setString(_kPendingAccountsKey, jsonEncode(remainingAccs));
    }

    final pendingOrdRaw = prefs.getString(_kPendingOrdersKey);
    if (pendingOrdRaw != null && pendingOrdRaw.isNotEmpty) {
      final pendingOrds =
          List<Map<String, dynamic>>.from(jsonDecode(pendingOrdRaw));
      final remainingOrds = <Map<String, dynamic>>[];

      for (final ord in pendingOrds) {
        try {
          final customerEmail = (ord['customer_email'] ?? '').toString();
          final foodName = (ord['food_name'] ?? '').toString();
          final staffEmail = (ord['staff_email'] ?? '').toString();
          final qty = (ord['quantity'] ?? 1) as int;
          final price = (ord['price'] ?? 0) as int;

          final existingOrder = await supabase
              .from('orders')
              .select()
              .eq('customer_email', customerEmail)
              .eq('food_name', foodName)
              .eq('staff_email', staffEmail)
              .inFilter('status', ['Queue', 'Pending'])
              .maybeSingle();

          if (existingOrder != null) {
            final newQty = (existingOrder['quantity'] as int) + qty;
            await supabase.from('orders').update({
              'quantity': newQty,
              'total': newQty * price,
            }).eq('id', existingOrder['id']);
          } else {
            await supabase.from('orders').insert(ord);
          }
        } catch (_) {
          remainingOrds.add(ord);
        }
      }

      await prefs.setString(_kPendingOrdersKey, jsonEncode(remainingOrds));
    }
  } catch (_) {
  } finally {
    _isSyncingPending = false;
  }
}

// I-preload ang menu items sa background para mabilis lumabas pagkapasok sa MenuPage
Future<void> prefetchMenu() async {
  try {
    final data = await supabase
        .from('menu_items')
        .select()
        .order('id', ascending: true);
    final items = List<Map<String, dynamic>>.from(data);
    await saveLocalMenu(items, preserveOffline: true);
    // I-cache sa background ang mga image URL para makita pa rin kahit offline
    for (final item in items) {
      final url = (item['image_url'] ?? '').toString();
      if (url.startsWith('http')) {
        getCachedNetworkImage(url);
      }
    }
  } catch (_) {}
}

String _imageCacheFileName(String url) {
  final hash = url.hashCode.toUnsigned(32).toRadixString(16);
  return '${hash}_${url.length}.img';
}

// I-save ang bytes ng network image sa local disk at memory para hindi mawala pag offline
Future<void> cacheNetworkImageBytes(String url, Uint8List bytes) async {
  if (url.isEmpty || bytes.isEmpty) return;
  _memoryImageCache[url] = bytes;
  if (kIsWeb) return;
  try {
    final dbPath = await getDatabasesPath();
    final cacheDir = Directory(p.join(dbPath, 'img_cache'));
    if (!await cacheDir.exists()) {
      await cacheDir.create(recursive: true);
    }
    final file = File(p.join(cacheDir.path, _imageCacheFileName(url)));
    await file.writeAsBytes(bytes, flush: true);
  } catch (_) {}
}

// Kunin ang cached image mula sa memory/disk, o i-download kung online at i-save sa disk
Future<Uint8List?> getCachedNetworkImage(String url) async {
  if (url.isEmpty) return null;
  final mem = _memoryImageCache[url];
  if (mem != null) return mem;
  if (kIsWeb) return null;

  try {
    final dbPath = await getDatabasesPath();
    final cacheDir = Directory(p.join(dbPath, 'img_cache'));
    final file = File(p.join(cacheDir.path, _imageCacheFileName(url)));
    if (await file.exists()) {
      final bytes = await file.readAsBytes();
      if (bytes.isNotEmpty) {
        _memoryImageCache[url] = bytes;
        return bytes;
      }
    }

    // Kung wala pa sa disk, subukan i-download (fail agad kung offline)
    final client = HttpClient();
    client.connectionTimeout = const Duration(seconds: 5);
    final req = await client.getUrl(Uri.parse(url));
    final res = await req.close().timeout(const Duration(seconds: 6));
    if (res.statusCode == 200) {
      final bytes = await consolidateHttpClientResponseBytes(res);
      if (bytes.isNotEmpty) {
        await cacheNetworkImageBytes(url, bytes);
        client.close();
        return bytes;
      }
    }
    client.close();
  } catch (_) {}
  return null;
}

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
