import 'dart:convert';
import 'package:flutter/material.dart';
import '../widgets/image_widget.dart';
import 'login_page.dart';
import 'order_page.dart';
import 'orders_page.dart';
import 'profile_page.dart';
import '../services/supabase_service.dart';

class MenuPage extends StatefulWidget {
  const MenuPage({super.key});

  @override
  State<MenuPage> createState() => _MenuPageState();
}

class _MenuPageState extends State<MenuPage> {
  // store filter ('All' = lahat ng stores)
  String _selectedStore = 'All';

  // menu list mula sa Supabase
  final Stream<List<Map<String, dynamic>>> _menuStream = supabase
      .from('menu_items')
      .stream(primaryKey: ['id'])
      .order('id', ascending: true);

  // orders ng student para sa badge count
  late final Stream<List<Map<String, dynamic>>> _studentOrdersStream = supabase
      .from('orders')
      .stream(primaryKey: ['id'])
      .eq('customer_email', currentStudentProfile['email'] ?? '');

  @override
  void initState() {
    super.initState();
    // Kung wala pang cache, mag-fast fetch agad para hindi maghintay sa WebSocket handshake
    if (cachedMenuItems.isEmpty) {
      prefetchMenu().then((_) {
        if (mounted && cachedMenuItems.isNotEmpty) {
          setState(() {});
        }
      });
    }

    // I-load mula sa disk cache kung may naka-save na profile picture URL
    final avatarUrl = (currentStudentProfile['avatarUrl'] ?? '') as String;
    if (currentStudentProfile['imageBytes'] == null &&
        avatarUrl.startsWith('http')) {
      getCachedNetworkImage(avatarUrl).then((bytes) {
        if (bytes != null && mounted) {
          setState(() {
            currentStudentProfile['imageBytes'] = bytes;
          });
        }
      });
    }
  }

  // Warning popup bago mag-logout
  void _confirmLogout() {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Logout'),
        content: const Text('Are you sure you want to log out?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            // Kulay pula para sa Logout confirmation button
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () {
              Navigator.pop(dialogContext);
              clearOrderCaches();
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(builder: (context) => const LoginPage()),
              );
            },
            child: const Text('Logout', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  // buksan ang OrderPage kung available ang item
  void _openOrderPage(Map<String, dynamic> item) {
    final isAvailable = item['is_available'] ?? true;
    final imageUrl = (item['image_url'] ?? '') as String;
    final description = (item['description'] ?? '') as String;
    final storeName = (item['store_name'] ?? '') as String;
    final staffEmail = (item['staff_email'] ?? '') as String;

    if (!isAvailable) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${item['name']} is out of stock'),
          // red snackbar bg pag sold out
          backgroundColor: Colors.red.shade700,
        ),
      );
      return;
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => OrderPage(
          name: item['name'],
          description: description,
          price: item['price'],
          image: imageUrl,
          staffEmail: staffEmail,
          storeName: storeName,
        ),
      ),
    );
  }

  // menu item card (grid)
  Widget _buildGridMenuCard(Map<String, dynamic> item, double cardWidth) {
    final isAvailable = item['is_available'] ?? true;
    final imageUrl = (item['image_url'] ?? '') as String;
    final description = (item['description'] ?? '') as String;
    final storeName = (item['store_name'] ?? '') as String;

    return SizedBox(
      width: cardWidth,
      child: GestureDetector(
        onTap: () => _openOrderPage(item),
        child: Container(
          decoration: BoxDecoration(
            // Puting card bg sa ibabaw ng cream menu screen
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xFFEADBC8)),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // malaking rounded picture sa itaas ng card
              Stack(
                children: [
                  Opacity(
                    opacity: isAvailable ? 1.0 : 0.75,
                    child: buildDishImage(
                      imageUrl: imageUrl,
                      width: cardWidth,
                      height: 135,
                      borderRadius: 16,
                    ),
                  ),
                  // 'out of stock' pill sa bottom-left ng picture pag ubos na
                  if (!isAvailable)
                    Positioned(
                      bottom: 10,
                      left: 10,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          // soft red/orange pill bg sa ibabaw ng image
                          color: Colors.red.shade400.withValues(alpha: 0.92),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Text(
                          'out of stock',
                          style: TextStyle(
                            // white text sa loob ng out of stock badge
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                ],
              ),

              // details sa ilalim ng picture: price, name, description, store + add button
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '₱${item['price']}',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        // itim pag available, grey pag out of stock
                        color: isAvailable ? Colors.black87 : Colors.grey.shade500,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      item['name'] ?? '',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        // itim pag available, grey pag out of stock
                        color: isAvailable ? Colors.black87 : Colors.grey.shade600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    SizedBox(
                      height: 34,
                      child: Text(
                        description,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.35,
                          // grey description text
                          color: isAvailable ? Colors.grey.shade700 : Colors.grey.shade500,
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),

                    // bottom row: store name sa kaliwa, '+' button sa kanan
                    SizedBox(
                      height: 36,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Expanded(
                            child: Text(
                              storeName.isNotEmpty ? storeName : 'Canteen',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                // subtle grey para sa store name
                                color: Colors.grey.shade500,
                              ),
                            ),
                          ),
                          if (isAvailable)
                            InkWell(
                              onTap: () => _openOrderPage(item),
                              borderRadius: BorderRadius.circular(18),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 7,
                                ),
                                decoration: BoxDecoration(
                                  // warm caramel brown na Order button
                                  color: const Color(0xFF9E7356),
                                  borderRadius: BorderRadius.circular(18),
                                ),
                                child: const Text(
                                  'Order',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    // puting text sa ibabaw ng Order button
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final avatarUrl = (currentStudentProfile['avatarUrl'] ?? '') as String;
    ImageProvider? avatarProvider;
    if (currentStudentProfile['imageBytes'] != null) {
      avatarProvider = MemoryImage(currentStudentProfile['imageBytes']!);
    } else if (avatarUrl.startsWith('data:image')) {
      try {
        avatarProvider = MemoryImage(base64Decode(avatarUrl.split(',').last));
      } catch (_) {}
    } else if (avatarUrl.isNotEmpty) {
      avatarProvider = NetworkImage(avatarUrl);
    }

    return Scaffold(
      // Warm cream background sa loob lang ng Canteen Menu screen
      backgroundColor: const Color(0xFFFDF5EB),
      // Header ng Student Menu screen
      appBar: AppBar(
        // Puting background para sa header bar
        backgroundColor: Colors.white,
        // Dark charcoal text at icons sa ibabaw ng puting header
        foregroundColor: const Color(0xFF1D202A),
        elevation: 0.5,
        title: const Text(
          'CanteenGo',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          // Profile button ng estudyante
          IconButton(
            icon: CircleAvatar(
              radius: 14,
              // Soft warm cream background ng avatar sa header
              backgroundColor: const Color(0xFFF3EAE3),
              backgroundImage: avatarProvider,
              child: avatarProvider == null
                  // Warm caramel brown para sa default person icon
                  ? const Icon(Icons.person, size: 18, color: Color(0xFF9E7356))
                  : null,
            ),
            tooltip: 'My Profile',
            onPressed: () async {
              final updated = await Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const ProfilePage()),
              );
              if (updated == true) {
                setState(() {});
              }
            },
          ),
          // My Orders button na may live count badge ng mga inorder na menu (hindi kasama ang Claimed at Deleted)
          StreamBuilder<List<Map<String, dynamic>>>(
            stream: _studentOrdersStream,
            builder: (context, snapshot) {
              final rawOrders = snapshot.hasData ? snapshot.data! : cachedStudentOrders;
              final myOrders = rawOrders
                  .where((o) => !globalPendingDeletedOrderIds.contains(o['id']))
                  .toList();
              final activeMyOrders = myOrders
                  .where((o) => ((o['status'] ?? 'Queue') as String) != 'Claimed')
                  .toList();
              final int totalOrderedQty = activeMyOrders.fold<int>(
                0,
                (sum, order) => sum + ((order['quantity'] ?? 0) as int),
              );

              return IconButton(
                tooltip: 'My Orders',
                icon: Badge(
                  isLabelVisible: totalOrderedQty > 0,
                  // Pulang badge background para madaling mapansin sa brown AppBar
                  backgroundColor: Colors.red,
                  // Kulay puti para sa numero sa loob ng badge
                  textColor: Colors.white,
                  label: Text('$totalOrderedQty'),
                  child: const Icon(Icons.shopping_bag_outlined),
                ),
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (context) => const OrdersPage()),
                  );
                },
              );
            },
          ),
          // Logout button pabalik sa Login screen (may warning popup muna)
          IconButton(
            icon: const Icon(Icons.logout),
            tooltip: 'Logout',
            onPressed: _confirmLogout,
          ),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Greeting banner para sa estudyante (capsule design katulad ng store filter bar)
          Container(
            width: double.infinity,
            margin: const EdgeInsets.fromLTRB(12, 8, 12, 4),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              // Warm tan/caramel na background katulad ng capsule bar
              color: const Color(0xFFDFB888),
              borderRadius: BorderRadius.circular(28),
            ),
            child: Row(
              children: [
                // Maliit na CanteenGo logo sa kaliwa ng pangalan ng estudyante
                Container(
                  width: 38,
                  height: 38,
                  decoration: const BoxDecoration(
                    // Dark slate na bilog para sa maliit na logo
                    color: Color(0xFF272B38),
                    shape: BoxShape.circle,
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Image.asset(
                    'canteen/canteengo_logo.png',
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => const Icon(
                      Icons.fastfood_rounded,
                      size: 20,
                      // Warm caramel brown fallback icon
                      color: Color(0xFF9E7356),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Hello, ${currentStudentProfile['name']}!',
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          // Kulay puti para sa pangalan ng estudyante
                          color: Color.fromARGB(255, 10, 7, 7),
                        ),
                      ),
                      Text(
                        'ID: ${currentStudentProfile['studentId']} • ${currentStudentProfile['course']}',
                        style: const TextStyle(
                          fontSize: 12,
                          // Soft cream-white para sa student ID at course text
                          color: Color.fromARGB(255, 0, 0, 0),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Live listahan ng mga tinda mula sa Supabase na naka-Grid Card layout
          Expanded(
            child: StreamBuilder<List<Map<String, dynamic>>>(
              initialData: cachedMenuItems.isNotEmpty ? cachedMenuItems : null,
              stream: _menuStream,
              builder: (context, snapshot) {
                if (snapshot.hasData) {
                  saveLocalMenu(snapshot.data!, preserveOffline: true);
                }

                if (snapshot.hasError && cachedMenuItems.isEmpty) {
                  return Center(
                    child: Text('Error loading menu: ${snapshot.error}'),
                  );
                }

                if (!snapshot.hasData && cachedMenuItems.isEmpty) {
                  // Skeleton placeholder cards habang naglo-load para mabilis tingnan
                  return LayoutBuilder(
                    builder: (context, constraints) {
                      final int columns = constraints.maxWidth >= 1050
                          ? 4
                          : constraints.maxWidth >= 700
                              ? 3
                              : 2;
                      final double cardWidth =
                          (constraints.maxWidth - 32 - (14 * (columns - 1))) / columns;
                      return GridView.builder(
                        padding: const EdgeInsets.all(16),
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: columns,
                          crossAxisSpacing: 14,
                          mainAxisSpacing: 14,
                          childAspectRatio: cardWidth / 255,
                        ),
                        itemCount: columns * 2,
                        itemBuilder: (context, index) => Container(
                          decoration: BoxDecoration(
                            // light grey skeleton card bg habang naglo-load
                            color: const Color(0xFFF3F3F5),
                            borderRadius: BorderRadius.circular(18),
                          ),
                        ),
                      );
                    },
                  );
                }

                final allMenu = snapshot.data ?? cachedMenuItems;
                if (allMenu.isEmpty) {
                  return const Center(child: Text('No menu items in the canteen yet.'));
                }

                // Kunin lahat ng unique store names para sa centered filter tabs
                final storeNames = <String>[
                  'All',
                  ...allMenu
                      .map((item) => (item['store_name'] ?? '').toString().trim())
                      .where((name) => name.isNotEmpty)
                      .toSet(),
                ];

                final activeFilter = storeNames.contains(_selectedStore) ? _selectedStore : 'All';
                final menu = activeFilter == 'All'
                    ? allMenu
                    : allMenu
                        .where((item) => (item['store_name'] ?? '').toString().trim() == activeFilter)
                        .toList();

                // I-group ang mga pagkain bawat tindahan
                final Map<String, List<Map<String, dynamic>>> groupedByStore = {};
                for (final item in menu) {
                  final rawStore = (item['store_name'] ?? '').toString().trim();
                  final label = rawStore.isNotEmpty ? rawStore : 'Canteen Store';
                  groupedByStore.putIfAbsent(label, () => []).add(item);
                }
                final storeSections = groupedByStore.entries.toList();

                return LayoutBuilder(
                  builder: (context, constraints) {
                    // Responsive columns: 4 sa malaking screen, 3 sa tablet, 2 sa phone
                    final double availableWidth = constraints.maxWidth - 24;
                    final int columns = constraints.maxWidth >= 1050
                        ? 4
                        : constraints.maxWidth >= 700
                            ? 3
                            : 2;
                    const double spacing = 8;
                    final double cardWidth =
                        (availableWidth - (spacing * (columns - 1))) / columns;

                    return ListView(
                      padding: const EdgeInsets.fromLTRB(12, 14, 12, 24),
                      children: [
                        // Centered heading katulad ng modern menu header
                        const Center(
                          child: Text(
                            'CANTEEN MENU',
                            style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 1.2,
                              // Warm caramel brown para sa main menu title
                              color: Color(0xFF9E7356),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),

                        // Centered Store Filter Capsule Bar (All Stores, JAJA Store, atbp.)
                        if (storeNames.length > 1)
                          Center(
                            child: SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: Container(
                                padding: const EdgeInsets.all(4),
                                decoration: BoxDecoration(
                                  // Soft cream capsule background katulad ng reference
                                  color: const Color.fromARGB(255, 224, 185, 136),
                                  borderRadius: BorderRadius.circular(30),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: storeNames.map((store) {
                                    final isSelected = store == activeFilter;
                                    final label = store == 'All' ? 'All Stores' : store;

                                    return GestureDetector(
                                      onTap: () {
                                        setState(() {
                                          _selectedStore = store;
                                        });
                                      },
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 18,
                                          vertical: 9,
                                        ),
                                        decoration: BoxDecoration(
                                          // Dark brown pill kapag napili, transparent kapag hindi
                                          color: isSelected
                                              ? const Color(0xFF6B350F)
                                              : Colors.transparent,
                                          borderRadius: BorderRadius.circular(25),
                                        ),
                                        child: Text(
                                          label,
                                          style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: isSelected
                                                ? FontWeight.bold
                                                : FontWeight.w600,
                                            // Puti kapag napili, dark brown kapag hindi
                                            color: isSelected
                                                ? Colors.white
                                                : const Color(0xFF5D3A22),
                                          ),
                                        ),
                                      ),
                                    );
                                  }).toList(),
                                ),
                              ),
                            ),
                          ),
                        const SizedBox(height: 16),

                        // Bawat tindahan at mga grid cards ng paninda nito
                        ...storeSections.map((section) {
                          final storeTitle = section.key;
                          final storeItems = section.value;

                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Store Header Bar
                              Padding(
                                padding: const EdgeInsets.only(top: 8, bottom: 14),
                                child: Row(
                                  children: [
                                    const Icon(
                                      Icons.storefront,
                                      size: 20,
                                      // Warm caramel brown para sa storefront icon
                                      color: Color(0xFF9E7356),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      storeTitle,
                                      style: const TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.bold,
                                        // Itim/dark grey para sa pangalan ng store sa puting background
                                        color: Colors.black87,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        // Soft warm cream na pill para sa item count
                                        color: const Color(0xFFF3EAE3),
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Text(
                                        '${storeItems.length} ${storeItems.length == 1 ? "item" : "items"}',
                                        style: const TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                          // Warm caramel brown text para sa bilang ng paninda
                                          color: Color(0xFF9E7356),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),

                              // Grid ng mga food cards para sa tindahang ito
                              Wrap(
                                spacing: spacing,
                                runSpacing: 10,
                                children: storeItems
                                    .map((item) => _buildGridMenuCard(item, cardWidth))
                                    .toList(),
                              ),
                              const SizedBox(height: 24),
                            ],
                          );
                        }),
                      ],
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
