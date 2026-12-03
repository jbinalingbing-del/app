import 'package:flutter/material.dart';
import 'image_widget.dart';
import 'login_page.dart';
import 'order_page.dart';
import 'orders_page.dart';
import 'profile_page.dart';
import 'supabase_service.dart';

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
          content: Text('Ubos na ang ${item['name']}'),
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
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.topCenter,
          children: [
            // card container
            Container(
              margin: const EdgeInsets.only(top: 44),
              padding: const EdgeInsets.fromLTRB(14, 54, 14, 14),
              decoration: BoxDecoration(
                // white bg pag available, grey pag sold out
                color: isAvailable ? Colors.white : Colors.grey.shade100,
                borderRadius: BorderRadius.circular(18),
                boxShadow: const [
                  BoxShadow(
                    // card shadow
                    color: Color(0x14000000),
                    blurRadius: 12,
                    offset: Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item['name'] ?? '',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      // black pag available, grey pag sold out
                      color: isAvailable ? Colors.black87 : Colors.grey.shade600,
                    ),
                  ),
                  if (storeName.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        Icon(
                          Icons.storefront,
                          size: 12,
                          // orange store icon
                          color: isAvailable ? Colors.orange.shade700 : Colors.grey.shade500,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            storeName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              // orange store name text
                              color: isAvailable ? Colors.orange.shade700 : Colors.grey.shade500,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 6),

                  // description (2 lines max para pantay yung cards)
                  SizedBox(
                    height: 36,
                    child: Text(
                      description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        height: 1.35,
                        // grey description text
                        color: isAvailable ? Colors.grey.shade600 : Colors.grey.shade400,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // price + order button
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Text(
                        '₱${item['price']}',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          // black price text
                          color: isAvailable ? Colors.black87 : Colors.grey.shade500,
                        ),
                      ),
                      InkWell(
                        onTap: () => _openOrderPage(item),
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                          decoration: BoxDecoration(
                            // orange button bg, grey pag sold out
                            color: isAvailable ? Colors.orange : Colors.grey.shade400,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                isAvailable ? 'Order' : 'Sold Out',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  // white button text
                                  color: Colors.white,
                                ),
                              ),
                              if (isAvailable) ...[
                                const SizedBox(width: 4),
                                const Icon(
                                  Icons.add,
                                  size: 14,
                                  // white plus icon
                                  color: Colors.white,
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // sold out badge sa top right pag wala nang stock
            if (!isAvailable)
              Positioned(
                top: 52,
                right: 10,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    // light red sold out badge bg
                    color: Colors.red.shade50,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: Colors.red.shade300),
                  ),
                  child: const Text(
                    'SOLD OUT',
                    style: TextStyle(
                      // red sold out text
                      color: Colors.red,
                      fontSize: 9,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),

            // circular dish image sa taas ng card
            Positioned(
              top: 0,
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: const BoxDecoration(
                  // white circle border around food pic
                  color: Colors.white,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      // circle shadow
                      color: Color(0x1F000000),
                      blurRadius: 10,
                      offset: Offset(0, 4),
                    ),
                  ],
                ),
                child: Stack(
                  children: [
                    Opacity(
                      opacity: isAvailable ? 1.0 : 0.4,
                      child: buildDishImage(
                        imageUrl: imageUrl,
                        width: 82,
                        height: 82,
                        borderRadius: 41,
                      ),
                    ),
                    if (!isAvailable)
                      Container(
                        width: 82,
                        height: 82,
                        decoration: const BoxDecoration(
                          // dark overlay pag out of stock
                          color: Colors.black38,
                          shape: BoxShape.circle,
                        ),
                        alignment: Alignment.center,
                        child: const Icon(
                          Icons.block,
                          // white block icon
                          color: Colors.white,
                          size: 28,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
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
    } else if (avatarUrl.isNotEmpty) {
      avatarProvider = NetworkImage(avatarUrl);
    }

    return Scaffold(
      // Light grey background para lumitaw nang maganda ang mga puting menu cards
      backgroundColor: const Color(0xFFF6F6F6),
      // Header ng Student Menu screen
      appBar: AppBar(
        // Kulay orange na background ng header bar
        backgroundColor: Colors.orange,
        // Kulay puting text at icons sa header bar
        foregroundColor: Colors.white,
        title: const Text(
          'CanteenGo',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          // Profile button ng estudyante
          IconButton(
            icon: CircleAvatar(
              radius: 14,
              // Kulay puting background ng avatar sa header
              backgroundColor: Colors.white,
              backgroundImage: avatarProvider,
              child: avatarProvider == null
                  // Kulay orange para sa default person icon
                  ? const Icon(Icons.person, size: 18, color: Colors.orange)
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
          // My Orders button na may live count badge ng mga inorder na menu
          StreamBuilder<List<Map<String, dynamic>>>(
            stream: _studentOrdersStream,
            builder: (context, snapshot) {
              final myOrders = snapshot.data ?? [];
              final int totalOrderedQty = myOrders.fold<int>(
                0,
                (sum, order) => sum + ((order['quantity'] ?? 0) as int),
              );

              return IconButton(
                tooltip: 'My Orders',
                icon: Badge(
                  isLabelVisible: totalOrderedQty > 0,
                  // Pulang badge background para madaling mapansin sa orange AppBar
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
          // Logout button pabalik sa Login screen
          IconButton(
            icon: const Icon(Icons.logout),
            tooltip: 'Logout',
            onPressed: () {
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(builder: (context) => const LoginPage()),
              );
            },
          ),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Greeting banner para sa estudyante
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            // Light orange na background para sa greeting banner
            color: Colors.orange.shade50,
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Kumusta, ${currentStudentProfile['name']}!',
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          // Kulay orange para sa pangalan ng estudyante
                          color: Colors.orange,
                        ),
                      ),
                      Text(
                        'ID: ${currentStudentProfile['studentId']} • ${currentStudentProfile['course']}',
                        style: TextStyle(
                          fontSize: 12,
                          // Kulay abo para sa student ID at course text
                          color: Colors.grey.shade700,
                        ),
                      ),
                    ],
                  ),
                ),
                TextButton(
                  onPressed: () async {
                    final updated = await Navigator.push(
                      context,
                      MaterialPageRoute(builder: (context) => const ProfilePage()),
                    );
                    if (updated == true) {
                      setState(() {});
                    }
                  },
                  child: const Text('Edit Profile'),
                ),
              ],
            ),
          ),

          // Live listahan ng mga tinda mula sa Supabase na naka-Grid Card layout
          Expanded(
            child: StreamBuilder<List<Map<String, dynamic>>>(
              stream: _menuStream,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Center(
                    child: Text('Error sa pag-load ng menu: ${snapshot.error}'),
                  );
                }

                if (!snapshot.hasData) {
                  return const Center(
                    child: CircularProgressIndicator(
                      // Kulay orange habang naglo-load ng menu mula sa Supabase
                      color: Colors.orange,
                    ),
                  );
                }

                final allMenu = snapshot.data!;
                if (allMenu.isEmpty) {
                  return const Center(child: Text('Wala pang menu items sa canteen.'));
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
                    final double availableWidth = constraints.maxWidth - 32;
                    final int columns = constraints.maxWidth >= 1050
                        ? 4
                        : constraints.maxWidth >= 700
                            ? 3
                            : 2;
                    const double spacing = 14;
                    final double cardWidth =
                        (availableWidth - (spacing * (columns - 1))) / columns;

                    return ListView(
                      padding: const EdgeInsets.fromLTRB(16, 18, 16, 30),
                      children: [
                        // Centered heading katulad ng modern menu header
                        const Center(
                          child: Text(
                            'CANTEEN MENU',
                            style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 1.2,
                              // Kulay orange para sa main menu title
                              color: Colors.deepOrange,
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),

                        // Centered Store Filter Tabs (All Stores, Main Canteen Stall, atbp.)
                        if (storeNames.length > 1)
                          Center(
                            child: Wrap(
                              spacing: 10,
                              runSpacing: 8,
                              alignment: WrapAlignment.center,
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
                                      horizontal: 16,
                                      vertical: 8,
                                    ),
                                    decoration: BoxDecoration(
                                      // Kulay orange kapag napili, transparent kapag hindi
                                      color: isSelected ? Colors.orange : Colors.transparent,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      label,
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: isSelected
                                            ? FontWeight.bold
                                            : FontWeight.w500,
                                        // Puti kapag napili, dark grey kapag hindi
                                        color: isSelected ? Colors.white : Colors.grey.shade700,
                                      ),
                                    ),
                                  ),
                                );
                              }).toList(),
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
                                      // Kulay orange para sa storefront icon
                                      color: Colors.orange,
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      storeTitle,
                                      style: const TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.bold,
                                        // Itim/dark grey para sa pangalan ng store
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
                                        // Light orange na pill para sa item count
                                        color: Colors.orange.shade100,
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Text(
                                        '${storeItems.length} ${storeItems.length == 1 ? "item" : "items"}',
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                          // Dark orange text para sa bilang ng paninda
                                          color: Colors.orange.shade900,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),

                              // Grid ng mga food cards para sa tindahang ito
                              Wrap(
                                spacing: spacing,
                                runSpacing: 20,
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
