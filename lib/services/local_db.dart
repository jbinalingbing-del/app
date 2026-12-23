import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

// SQLite local database helper (ginagamit sa phone para gumana kahit walang WiFi)
class LocalDb {
  static Database? _db;

  // Buksan o i-create ang canteengo_local.db file sa phone
  static Future<Database> get database async {
    if (_db != null) return _db!;

    final dbPath = await getDatabasesPath();
    final fullPath = p.join(dbPath, 'canteengo_local.db');

    _db = await openDatabase(
      fullPath,
      version: 2,
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await db.delete(
            'local_menu_items',
            where:
                "staff_email = ? AND name IN ('Chicken Adobo', 'Pork Sinigang', 'Fried Chicken', 'Pancit Canton', 'Hotdog Sandwich', 'Iced Tea')",
            whereArgs: ['staff@gmail.com'],
          );
        }
      },
      onCreate: (db, version) async {
        // Table para sa offline accounts at pending sync accounts
        await db.execute('''
          CREATE TABLE local_accounts (
            email TEXT PRIMARY KEY,
            role TEXT,
            name TEXT,
            store_name TEXT,
            student_id TEXT,
            course TEXT,
            phone TEXT,
            password TEXT,
            avatar_url TEXT,
            pending_sync INTEGER DEFAULT 0
          )
        ''');

        // Table para sa cached menu items
        await db.execute('''
          CREATE TABLE local_menu_items (
            id INTEGER PRIMARY KEY,
            name TEXT,
            description TEXT,
            price INTEGER,
            image_url TEXT,
            is_available INTEGER,
            staff_email TEXT,
            store_name TEXT
          )
        ''');

        // Table para sa cached orders at offline pending orders
        await db.execute('''
          CREATE TABLE local_orders (
            local_id INTEGER PRIMARY KEY AUTOINCREMENT,
            remote_id INTEGER,
            food_name TEXT,
            price INTEGER,
            quantity INTEGER,
            total INTEGER,
            status TEXT,
            image_url TEXT,
            customer_name TEXT,
            customer_email TEXT,
            student_id TEXT,
            course TEXT,
            staff_email TEXT,
            store_name TEXT,
            pending_sync INTEGER DEFAULT 0
          )
        ''');

        // Default demo accounts para siguradong may magagamit kahit walang WiFi sa unang bukas
        await db.insert('local_accounts', {
          'email': 'student@gbox.edu.ph',
          'role': 'Student',
          'name': 'JAJA',
          'store_name': '',
          'student_id': '2024-00123',
          'course': 'ACT - 2A',
          'phone': '09123456789',
          'password': 'password123',
          'avatar_url': '',
          'pending_sync': 0,
        });
        await db.insert('local_accounts', {
          'email': 'staff@gmail.com',
          'role': 'Staff',
          'name': 'Canteen Staff',
          'store_name': 'Main Canteen Stall',
          'student_id': '',
          'course': '',
          'phone': '',
          'password': 'password123',
          'avatar_url': '',
          'pending_sync': 0,
        });
      },
    );

    return _db!;
  }

  // I-save o i-update ang menu items sa SQLite
  static Future<void> saveMenu(List<Map<String, dynamic>> items) async {
    final db = await database;
    final batch = db.batch();
    batch.delete('local_menu_items');
    for (final item in items) {
      batch.insert(
        'local_menu_items',
        {
          'id': item['id'],
          'name': item['name'] ?? '',
          'description': item['description'] ?? '',
          'price': item['price'] ?? 0,
          'image_url': item['image_url'] ?? '',
          'is_available': (item['is_available'] ?? true) == true ? 1 : 0,
          'staff_email': item['staff_email'] ?? '',
          'store_name': item['store_name'] ?? '',
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    await batch.commit(noResult: true);
  }

  // Kunin lahat ng menu items mula sa SQLite
  static Future<List<Map<String, dynamic>>> getMenu() async {
    final db = await database;
    final rows = await db.query('local_menu_items', orderBy: 'id ASC');
    return rows.map((row) {
      return {
        'id': row['id'],
        'name': row['name'],
        'description': row['description'],
        'price': row['price'],
        'image_url': row['image_url'],
        'is_available': (row['is_available'] ?? 1) == 1,
        'staff_email': row['staff_email'],
        'store_name': row['store_name'],
      };
    }).toList();
  }

  // I-save ang account sa SQLite (may pending_sync flag kung ginawa habang offline)
  static Future<void> saveAccount(
    Map<String, dynamic> acc, {
    bool pendingSync = false,
  }) async {
    final db = await database;
    await db.insert(
      'local_accounts',
      {
        'email': (acc['email'] ?? '').toString().toLowerCase(),
        'role': acc['role'] ?? 'Student',
        'name': acc['name'] ?? '',
        'store_name': acc['store_name'] ?? '',
        'student_id': acc['student_id'] ?? '',
        'course': acc['course'] ?? '',
        'phone': acc['phone'] ?? '',
        'password': acc['password'] ?? '',
        'avatar_url': acc['avatar_url'] ?? '',
        'pending_sync': pendingSync ? 1 : 0,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  // Kunin lahat ng accounts mula sa SQLite
  static Future<List<Map<String, dynamic>>> getAccounts() async {
    final db = await database;
    return await db.query('local_accounts');
  }

  // Kunin ang mga accounts na hindi pa na-sync sa Supabase
  static Future<List<Map<String, dynamic>>> getPendingAccounts() async {
    final db = await database;
    return await db.query(
      'local_accounts',
      where: 'pending_sync = ?',
      whereArgs: [1],
    );
  }

  // I-mark bilang synced na ang account sa SQLite
  static Future<void> markAccountSynced(String email) async {
    final db = await database;
    await db.update(
      'local_accounts',
      {'pending_sync': 0},
      where: 'email = ?',
      whereArgs: [email.toLowerCase()],
    );
  }

  // I-save ang synced orders sa SQLite (hindi binubura ang pending offline orders)
  static Future<void> saveSyncedOrders(List<Map<String, dynamic>> orders) async {
    final db = await database;
    final batch = db.batch();
    batch.delete('local_orders', where: 'pending_sync = ?', whereArgs: [0]);
    for (final ord in orders) {
      // Huwag i-duplicate ang pending offline orders
      if ((ord['pending_sync'] ?? 0) == 1) continue;
      final idVal = ord['id'];
      if (idVal is int && idVal >= 1000000000000) continue;

      batch.insert('local_orders', {
        'remote_id': ord['id'],
        'food_name': ord['food_name'] ?? '',
        'price': ord['price'] ?? 0,
        'quantity': ord['quantity'] ?? 1,
        'total': ord['total'] ?? 0,
        'status': ord['status'] ?? 'Queue',
        'image_url': ord['image_url'] ?? '',
        'customer_name': ord['customer_name'] ?? 'Student',
        'customer_email': (ord['customer_email'] ?? '').toString().trim().toLowerCase(),
        'student_id': ord['student_id'] ?? '',
        'course': ord['course'] ?? '',
        'staff_email': (ord['staff_email'] ?? '').toString().trim().toLowerCase(),
        'store_name': ord['store_name'] ?? '',
        'pending_sync': 0,
      });
    }
    await batch.commit(noResult: true);
  }

  // Mag-add ng offline pending order sa SQLite
  static Future<void> addPendingOrder(Map<String, dynamic> ord) async {
    final db = await database;
    await db.insert('local_orders', {
      'remote_id': null,
      'food_name': ord['food_name'] ?? '',
      'price': ord['price'] ?? 0,
      'quantity': ord['quantity'] ?? 1,
      'total': ord['total'] ?? 0,
      'status': ord['status'] ?? 'Queue',
      'image_url': ord['image_url'] ?? '',
      'customer_name': ord['customer_name'] ?? 'Student',
      'customer_email': ord['customer_email'] ?? '',
      'student_id': ord['student_id'] ?? '',
      'course': ord['course'] ?? '',
      'staff_email': ord['staff_email'] ?? '',
      'store_name': ord['store_name'] ?? '',
      'pending_sync': 1,
    });
  }

  // Kunin lahat ng orders mula sa SQLite (pinakabago sa itaas)
  static Future<List<Map<String, dynamic>>> getOrders() async {
    final db = await database;
    final rows = await db.query('local_orders', orderBy: 'local_id DESC');
    return rows.map((row) {
      return {
        'id': row['remote_id'] ?? row['local_id'],
        'local_id': row['local_id'],
        'food_name': row['food_name'],
        'price': row['price'],
        'quantity': row['quantity'],
        'total': row['total'],
        'status': row['status'],
        'image_url': row['image_url'],
        'customer_name': row['customer_name'],
        'customer_email': row['customer_email'],
        'student_id': row['student_id'],
        'course': row['course'],
        'staff_email': row['staff_email'],
        'store_name': row['store_name'],
        'pending_sync': row['pending_sync'],
      };
    }).toList();
  }

  // Kunin ang mga pending orders na hindi pa na-sync sa Supabase
  static Future<List<Map<String, dynamic>>> getPendingOrders() async {
    final db = await database;
    return await db.query(
      'local_orders',
      where: 'pending_sync = ?',
      whereArgs: [1],
    );
  }

  // Tanggalin sa pending list ang na-sync nang order
  static Future<void> deletePendingOrder(int localId) async {
    final db = await database;
    await db.delete(
      'local_orders',
      where: 'local_id = ?',
      whereArgs: [localId],
    );
  }

  // Palitan ang temporary offline menu ID ng totoong Supabase row pagkatapos mag-sync
  static Future<void> replaceMenuItem(int oldId, Map<String, dynamic> syncedItem) async {
    final db = await database;
    await db.delete('local_menu_items', where: 'id = ?', whereArgs: [oldId]);
    await db.insert(
      'local_menu_items',
      {
        'id': syncedItem['id'],
        'name': syncedItem['name'] ?? '',
        'description': syncedItem['description'] ?? '',
        'price': syncedItem['price'] ?? 0,
        'image_url': syncedItem['image_url'] ?? '',
        'is_available': (syncedItem['is_available'] ?? true) == true ? 1 : 0,
        'staff_email': (syncedItem['staff_email'] ?? '').toString().trim().toLowerCase(),
        'store_name': syncedItem['store_name'] ?? '',
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  // I-clear ang orders pag nag-logout
  static Future<void> clearOrders() async {
    final db = await database;
    await db.delete('local_orders', where: 'pending_sync = ?', whereArgs: [0]);
  }
}
