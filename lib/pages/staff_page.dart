import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../widgets/image_widget.dart';
import 'login_page.dart';
import 'staff_profile_page.dart';
import '../services/supabase_service.dart';

class StaffPage extends StatefulWidget {
  const StaffPage({super.key});

  @override
  State<StaffPage> createState() => _StaffPageState();
}

class _StaffPageState extends State<StaffPage> with SingleTickerProviderStateMixin {
  final ImagePicker _picker = ImagePicker();
  late TabController _tabController;

  // Mga choices para sa status dropdown ng Staff
  final List<String> _statusOptions = ['Queue', 'Preparing', 'Ready'];
  bool _isMenuCheckingOnline = true;
  // Tandaan ang mga kaka-delete na ID para hindi bumalik sa listahan habang nag-sync pa sa Supabase
  final Set<dynamic> _pendingDeletedMenuIds = {};
  final Set<dynamic> _knownOrderIds = {};

  String get _staffEmail =>
      (currentStaffProfile['email'] ?? '').toString().trim().toLowerCase();

  List<Map<String, dynamic>> get _cachedStaffMenu => cachedMenuItems
      .where((m) =>
          (m['staff_email'] ?? '').toString().trim().toLowerCase() ==
          _staffEmail)
      .toList();

  Future<void> staffDeleteOrder(Map<String, dynamic> order) async {
    final messenger = ScaffoldMessenger.of(context);
    final id = order['id'];
    cachedStaffOrders.removeWhere((o) => o['id'] == id);
    cachedStudentOrders.removeWhere((o) => o['id'] == id);
    globalPendingDeletedOrderIds.add(id);
    setState(() {});
    messenger.showSnackBar(
      const SnackBar(content: Text('Order deleted')),
    );

    saveLocalStaffOrders(cachedStaffOrders);
    supabase
        .from('orders')
        .delete()
        .eq('id', id)
        .timeout(const Duration(seconds: 3))
        .then((_) {})
        .catchError((_) {});
  }

  void confirmStaffDeleteOrder(Map<String, dynamic> order) {
    final foodName = order['food_name'] ?? 'this order';
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete Order'),
        content: Text('Are you sure you want to delete "$foodName"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () {
              Navigator.pop(dialogContext);
              staffDeleteOrder(order);
            },
            child: const Text('Delete', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  void _syncStaffMenuToCache(List<Map<String, dynamic>> remoteItems) {
    final filteredRemote = remoteItems
        .where((m) => !_pendingDeletedMenuIds.contains(m['id']))
        .toList();
    final otherStaffItems = cachedMenuItems
        .where((m) =>
            (m['staff_email'] ?? '').toString().trim().toLowerCase() !=
            _staffEmail)
        .toList();
    final remoteIds = filteredRemote.map((m) => m['id']).toSet();
    final offlineOnlyForStaff = cachedMenuItems.where((m) {
      final id = m['id'];
      final owner = (m['staff_email'] ?? '').toString().trim().toLowerCase();
      return owner == _staffEmail &&
          id is int &&
          id >= 1000000000000 &&
          !remoteIds.contains(id);
    });
    saveLocalMenu([
      ...otherStaffItems,
      ...filteredRemote,
      ...offlineOnlyForStaff,
    ]);
  }

  // Streams para live na mag-update ang sariling Orders at sariling Menu ng tindahan mula sa Supabase
  late final Stream<List<Map<String, dynamic>>> _ordersStream = supabase
      .from('orders')
      .stream(primaryKey: ['id'])
      .eq('staff_email', _staffEmail)
      .order('id', ascending: false);

  late final Stream<List<Map<String, dynamic>>> _menuStream = supabase
      .from('menu_items')
      .stream(primaryKey: ['id'])
      .eq('staff_email', _staffEmail)
      .order('id', ascending: true);

  @override
  void initState() {
    super.initState();
    // Dalawang tab para sa Staff: Orders (0) at Manage Menu (1)
    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(() {
      setState(() {});
    });

    // I-sync muna ang offline orders/menu kung bumalik na ang WiFi
    syncPendingData().then((_) {
      if (mounted) setState(() {});
    });

    // Fast REST fetch ng staff orders at sariling menu para mabilis magpakita ang screen
    if (_staffEmail.isNotEmpty) {
      supabase
          .from('orders')
          .select()
          .eq('staff_email', _staffEmail)
          .order('id', ascending: false)
          .timeout(const Duration(seconds: 3))
          .then((data) async {
        await saveLocalStaffOrders(List<Map<String, dynamic>>.from(data));
        if (mounted) setState(() {});
      }).catchError((_) {});

      supabase
          .from('menu_items')
          .select()
          .eq('staff_email', _staffEmail)
          .order('id', ascending: true)
          .timeout(const Duration(milliseconds: 1500))
          .then((data) {
        _syncStaffMenuToCache(List<Map<String, dynamic>>.from(data));
        if (mounted) {
          setState(() => _isMenuCheckingOnline = false);
        }
      }).catchError((_) {
        if (mounted) {
          setState(() => _isMenuCheckingOnline = false);
        }
      });
    } else {
      _isMenuCheckingOnline = false;
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  // Palitan ang status ng order sa Supabase o sa local SQLite kung walang WiFi
  Future<void> updateStatus(int orderId, String status) async {
    try {
      await supabase
          .from('orders')
          .update({'status': status})
          .eq('id', orderId)
          .timeout(const Duration(seconds: 3));
    } catch (_) {
      // Offline demo fallback: i-update sa local cache
      setState(() {
        for (final o in cachedStaffOrders) {
          if (o['id'] == orderId) o['status'] = status;
        }
        for (final o in cachedStudentOrders) {
          if (o['id'] == orderId) o['status'] = status;
        }
      });
      await saveLocalStudentOrders(cachedStudentOrders);
    }
  }

  // Kulay para sa bawat status sa dropdown
  Color _statusColor(String status) {
    switch (status) {
      case 'Preparing':
        // Kulay asul kapag inihahanda pa ang order
        return Colors.blue;
      case 'Ready':
        // Kulay berde kapag handa na i-pickup ang order
        return Colors.green;
      case 'Claimed':
        // Kulay purple kapag nakuha/na-claim na ang order
        return Colors.purple;
      default:
        // Kulay orange kapag nasa Queue pa
        return Colors.orange;
    }
  }

  // Mag-add o mag-edit ng menu item (Staff lang ang makakagawa, online o offline)
  void showAddMenuDialog() => showMenuFormDialog();

  void showMenuFormDialog({Map<String, dynamic>? existingItem}) {
    final isEditing = existingItem != null;
    final nameController =
        TextEditingController(text: existingItem?['name'] ?? '');
    final descController =
        TextEditingController(text: existingItem?['description'] ?? '');
    final priceController = TextEditingController(
      text: existingItem != null ? '${existingItem['price']}' : '',
    );
    final existingImageUrl = (existingItem?['image_url'] ?? '').toString();
    Uint8List? pickedBytes;
    bool isSaving = false;
    String? nameError;
    String? priceError;

    showDialog(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => Dialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          // Puting background para malinis tingnan ang Add/Edit Menu popup
          backgroundColor: Colors.white,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isEditing ? 'Edit Menu Item' : 'Add New Menu Item',
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Preview ng napiling image mula sa gallery
                    GestureDetector(
                      onTap: () async {
                        try {
                          final picked = await _picker.pickImage(
                            source: ImageSource.gallery,
                            maxWidth: 800,
                            maxHeight: 800,
                            imageQuality: 85,
                          );
                          if (picked != null) {
                            final bytes = await picked.readAsBytes();
                            if (!dialogContext.mounted) return;
                            setDialogState(() {
                              pickedBytes = bytes;
                            });
                          }
                        } catch (e) {
                          if (!mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Could not open image: $e'),
                              // Kulay pula para sa error alert
                              backgroundColor: Colors.red,
                            ),
                          );
                        }
                      },
                      child: Container(
                        height: 140,
                        width: double.infinity,
                        decoration: BoxDecoration(
                          // Light brown na background ng photo picker box
                          color: const Color(0xFF272B38),
                          borderRadius: BorderRadius.circular(12),
                          // Light brown na border sa paligid ng box
                          border: Border.all(color: const Color(0xFF9E7356), width: 1.5),
                        ),
                        child: pickedBytes != null
                            ? ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child: Image.memory(
                                  pickedBytes!,
                                  fit: BoxFit.cover,
                                  width: double.infinity,
                                  height: 140,
                                  errorBuilder: (context, error, stackTrace) => Center(
                                    child: Text(
                                      'Cannot preview this image format',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        fontSize: 12,
                                        // Kulay pula para sa preview error text
                                        color: Colors.red.shade700,
                                      ),
                                    ),
                                  ),
                                ),
                              )
                            : existingImageUrl.isNotEmpty
                                ? Stack(
                                    fit: StackFit.expand,
                                    children: [
                                      buildDishImage(
                                        imageUrl: existingImageUrl,
                                        width: double.infinity,
                                        height: 140,
                                        borderRadius: 12,
                                      ),
                                      Positioned(
                                        bottom: 8,
                                        right: 8,
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 4,
                                          ),
                                          decoration: BoxDecoration(
                                            // Madilim na overlay para malinaw ang change photo label
                                            color: Colors.black54,
                                            borderRadius: BorderRadius.circular(8),
                                          ),
                                          child: const Text(
                                            'Tap to change photo',
                                            style: TextStyle(
                                              // Kulay puting text sa overlay
                                              color: Colors.white,
                                              fontSize: 11,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  )
                                : Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: const [
                                  // Kulay brown para sa camera icon
                                  Icon(Icons.add_a_photo, size: 40, color: Color(0xFF9E7356)),
                                  SizedBox(height: 8),
                                  Text(
                                    'Tap to choose photo from gallery',
                                    // Kulay brown para sa text guide
                                    style: TextStyle(color: Color(0xFF9E7356), fontWeight: FontWeight.w600),
                                  ),
                                ],
                              ),
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Food name input
                    TextField(
                      controller: nameController,
                      onChanged: (_) {
                        if (nameError != null) {
                          setDialogState(() => nameError = null);
                        }
                      },
                      decoration: InputDecoration(
                        labelText: 'Food Name',
                        hintText: 'e.g. Chicken Adobo',
                        errorText: nameError,
                        // Kulay pula para sa error message sa ilalim ng field
                        errorStyle: const TextStyle(color: Colors.red),
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Description ng pagkain
                    TextField(
                      controller: descController,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Description',
                        hintText: 'e.g. With steamed rice and special sauce',
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Price input
                    TextField(
                      controller: priceController,
                      keyboardType: TextInputType.number,
                      onChanged: (_) {
                        if (priceError != null) {
                          setDialogState(() => priceError = null);
                        }
                      },
                      decoration: InputDecoration(
                        labelText: 'Price',
                        prefixText: '₱ ',
                        errorText: priceError,
                        // Kulay pula para sa error message sa ilalim ng field
                        errorStyle: const TextStyle(color: Colors.red),
                      ),
                    ),
                    const SizedBox(height: 20),

                    // Cancel at Add buttons
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        TextButton(
                          onPressed: isSaving ? null : () => Navigator.pop(dialogContext),
                          child: const Text('Cancel'),
                        ),
                        const SizedBox(width: 8),
                        ElevatedButton(
                          // Kulay brown na background ng Add button
                          style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF9E7356)),
                          onPressed: isSaving
                              ? null
                              : () async {
                                  final name = nameController.text.trim();
                                  final description = descController.text.trim();
                                  final priceText = priceController.text.trim();

                                  final price = int.tryParse(priceText);
                                  String? nameErr;
                                  String? priceErr;

                                  if (name.isEmpty) {
                                    nameErr = 'Please enter a food name.';
                                  }
                                  if (priceText.isEmpty) {
                                    priceErr = 'Please enter a price.';
                                  } else if (price == null || price <= 0) {
                                    priceErr = 'Please enter a valid price.';
                                  }

                                  if (nameErr != null || priceErr != null) {
                                    setDialogState(() {
                                      nameError = nameErr;
                                      priceError = priceErr;
                                    });
                                    return;
                                  }

                                  final validPrice = price!;
                                  setDialogState(() {
                                    nameError = null;
                                    priceError = null;
                                    isSaving = true;
                                  });

                                  if (isEditing) {
                                    // Edit existing menu item (online o offline)
                                    String imageUrl = existingImageUrl;
                                    bool savedOffline = false;

                                    if (pickedBytes != null) {
                                      try {
                                        imageUrl = await uploadImageToSupabase(
                                                pickedBytes!, 'menu')
                                            .timeout(const Duration(seconds: 12));
                                        await cacheNetworkImageBytes(
                                            imageUrl, pickedBytes!);
                                      } catch (_) {
                                        savedOffline = true;
                                        imageUrl =
                                            'data:image/jpeg;base64,${base64Encode(pickedBytes!)}';
                                      }
                                    }

                                    final updatedFields = {
                                      'name': name,
                                      'description': description,
                                      'price': validPrice,
                                      'image_url': imageUrl,
                                    };

                                    for (final m in cachedMenuItems) {
                                      if (m['id'] == existingItem['id']) {
                                        m['name'] = name;
                                        m['description'] = description;
                                        m['price'] = validPrice;
                                        m['image_url'] = imageUrl;
                                      }
                                    }
                                    await saveLocalMenu(cachedMenuItems);

                                    try {
                                      await supabase
                                          .from('menu_items')
                                          .update(updatedFields)
                                          .eq('id', existingItem['id'])
                                          .timeout(const Duration(seconds: 5));
                                    } catch (_) {
                                      savedOffline = true;
                                    }

                                    if (!dialogContext.mounted) return;
                                    Navigator.pop(dialogContext);

                                    if (!mounted) return;
                                    setState(() {});
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          savedOffline
                                              ? 'Updated "$name" locally (Offline Mode)'
                                              : 'Updated "$name" in menu',
                                        ),
                                        // Berde kung online, orange kung offline
                                        backgroundColor: savedOffline
                                            ? Colors.orange
                                            : Colors.green,
                                      ),
                                    );
                                    return;
                                  }

                                  final newMenuItem = {
                                    'name': name,
                                    'description': description,
                                    'price': validPrice,
                                    'image_url': '',
                                    'is_available': true,
                                    'staff_email': _staffEmail,
                                    'store_name': currentStaffProfile['storeName'] ?? '',
                                  };

                                  try {
                                    String imageUrl = '';
                                    // Kung may piniling photo, i-upload muna sa Supabase Storage at i-cache sa disk
                                    if (pickedBytes != null) {
                                      imageUrl = await uploadImageToSupabase(pickedBytes!, 'menu')
                                          .timeout(const Duration(seconds: 12));
                                      await cacheNetworkImageBytes(imageUrl, pickedBytes!);
                                    }

                                    newMenuItem['image_url'] = imageUrl;

                                    // I-insert ang bagong pagkain (kasama ang description at may-ari ng tindahan) sa Supabase
                                    final inserted = await supabase
                                        .from('menu_items')
                                        .insert(newMenuItem)
                                        .select()
                                        .single()
                                        .timeout(const Duration(seconds: 5));
                                    await saveLocalMenu([
                                      ...cachedMenuItems,
                                      Map<String, dynamic>.from(inserted),
                                    ]);

                                    if (!dialogContext.mounted) return;
                                    Navigator.pop(dialogContext);

                                    if (!mounted) return;
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text('Added "$name" to menu'),
                                        // Kulay berde para sa success notification
                                        backgroundColor: Colors.green,
                                      ),
                                    );
                                  } catch (_) {
                                    // Offline demo fallback: i-save sa local SQLite kasama ang picture (base64)
                                    final localItem = Map<String, dynamic>.from(newMenuItem);
                                    if (pickedBytes != null) {
                                      localItem['image_url'] =
                                          'data:image/jpeg;base64,${base64Encode(pickedBytes!)}';
                                    }
                                    localItem['id'] = DateTime.now().millisecondsSinceEpoch;
                                    cachedMenuItems = [...cachedMenuItems, localItem];
                                    await saveLocalMenu(cachedMenuItems);

                                    if (!dialogContext.mounted) return;
                                    Navigator.pop(dialogContext);

                                    if (!mounted) return;
                                    setState(() {});
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text('Added "$name" locally (Offline Mode)'),
                                        // Kulay orange para sa offline save notification
                                        backgroundColor: Colors.orange,
                                      ),
                                    );
                                  }
                                },
                          child: isSaving
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    // Kulay puting spinner habang nag-uupload
                                    color: Colors.white,
                                    strokeWidth: 2,
                                  ),
                                )
                              // Kulay puting text ng Add/Save button
                              : Text(
                                  isEditing ? 'Save' : 'Add',
                                  style: const TextStyle(color: Colors.white),
                                ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  // Tanggalin ang menu item sa Supabase (Staff lang ang makakabura)
  void confirmDeleteMenu(Map<String, dynamic> item) {
    final itemName = item['name'];

    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete Menu Item'),
        content: Text('Are you sure you want to remove "$itemName" from the menu?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            // Pulang background para sa Delete confirmation button
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () {
              // Instant delete sa UI at local SQLite, tapos i-sync sa Supabase sa background
              final id = item['id'];
              _pendingDeletedMenuIds.add(id);
              cachedMenuItems.removeWhere((m) => m['id'] == id);
              saveLocalMenu(cachedMenuItems);
              Navigator.pop(dialogContext);
              setState(() {});
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Deleted "$itemName" from menu')),
              );

              supabase
                  .from('menu_items')
                  .delete()
                  .eq('id', id)
                  .timeout(const Duration(seconds: 3))
                  .then((_) {})
                  .catchError((_) {});
            },
            // Kulay puting text sa ibabaw ng pulang button
            child: const Text('Delete', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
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

  @override
  Widget build(BuildContext context) {
    final storeName = (currentStaffProfile['storeName'] ?? '').toString().trim();

    return Scaffold(
      backgroundColor: Colors.white,
      // Header ng Staff Dashboard
      appBar: AppBar(
        // Warm caramel brown header bar
        backgroundColor: const Color(0xFF9E7356),
        title: Text(storeName.isNotEmpty ? storeName : 'Staff Dashboard'),
        actions: [
          // Edit Profile button ng Staff
          IconButton(
            icon: const Icon(Icons.person_outline),
            tooltip: 'Edit Profile',
            onPressed: () async {
              final updated = await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const StaffProfilePage(),
                ),
              );
              if (updated == true && mounted) {
                setState(() {});
              }
            },
          ),
          // Logout button pabalik sa Login screen (may warning popup muna)
          IconButton(
            icon: const Icon(Icons.logout),
            tooltip: 'Logout',
            onPressed: _confirmLogout,
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          // Kulay puti para sa indicator line at active tab text
          indicatorColor: Colors.white,
          labelColor: Colors.white,
          // Bahagyang transparent na puti para sa hindi active na tab
          unselectedLabelColor: Colors.white70,
          tabs: const [
            Tab(icon: Icon(Icons.receipt_long), text: 'Orders'),
            Tab(icon: Icon(Icons.restaurant_menu), text: 'Manage Menu'),
          ],
        ),
      ),
      // Lalabas lang ang '+ Add Menu' button kapag nasa Manage Menu tab (index == 1)
      floatingActionButton: _tabController.index == 1
          ? FloatingActionButton.extended(
              onPressed: showAddMenuDialog,
              // Warm caramel brown na background ng '+ Add Menu' button
              backgroundColor: const Color(0xFF9E7356),
              // Kulay puti para sa '+' icon
              icon: const Icon(Icons.add, color: Colors.white),
              // Kulay puti para sa label text
              label: const Text('Add Menu', style: TextStyle(color: Colors.white)),
            )
          : null,
      body: TabBarView(
        controller: _tabController,
        children: [
          // TAB 1: Incoming Orders mula sa Supabase (may Status Dropdown: Queue, Preparing, Ready)
          StreamBuilder<List<Map<String, dynamic>>>(
            stream: _ordersStream,
            builder: (context, snapshot) {
              if (!snapshot.hasError && snapshot.hasData) {
                saveLocalStaffOrders(snapshot.data!);
                final currentIds = snapshot.data!.map((o) => o['id']).toSet();
                if (_knownOrderIds.isNotEmpty) {
                  final newOrders = snapshot.data!
                      .where((o) => !_knownOrderIds.contains(o['id']) && (o['status'] ?? 'Queue') == 'Queue')
                      .toList();
                  if (newOrders.isNotEmpty) {
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      if (mounted) {
                        final firstNew = newOrders.first;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('🔔 Bagong Order: ${firstNew['quantity']}x ${firstNew['food_name']} mula kay ${firstNew['customer_name'] ?? "Student"}!'),
                            backgroundColor: const Color(0xFF9E7356),
                            duration: const Duration(seconds: 4),
                          ),
                        );
                      }
                    });
                  }
                }
                _knownOrderIds.addAll(currentIds);
              }

              final cachedOrdersForStaff = cachedStaffOrders
                  .where((o) =>
                      (o['staff_email'] ?? '').toString().trim().toLowerCase() ==
                      _staffEmail)
                  .toList();

              final pendingForStaff = cachedOrdersForStaff
                  .where((o) =>
                      (o['pending_sync'] ?? 0) == 1 ||
                      (o['id'] is int && (o['id'] as int) >= 1000000000000))
                  .toList();

              final orders = (!snapshot.hasError && snapshot.hasData)
                  ? [...pendingForStaff, ...snapshot.data!]
                  : cachedOrdersForStaff;

              if (orders.isEmpty) {
                return const Center(child: Text('No incoming orders'));
              }

              final queueOrders = orders
                  .where((o) => ((o['status'] ?? 'Queue') as String) == 'Queue')
                  .toList();

              return ListView.builder(
                itemCount: orders.length,
                itemBuilder: (context, index) {
                        final order = orders[index];
                        // Kung lumang 'Pending' ang status, ituring bilang 'Queue'
                        final rawStatus = (order['status'] ?? 'Queue') as String;
                        final currentStatus = rawStatus == 'Claimed'
                            ? 'Claimed'
                            : (_statusOptions.contains(rawStatus) ? rawStatus : 'Queue');
                        final statusColor = _statusColor(currentStatus);

                        return Card(
                          margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          child: ListTile(
                            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                            leading: buildDishImage(
                              imageUrl: order['image_url'],
                              width: 50,
                              height: 50,
                            ),
                            title: Text(
                              '${order['quantity']} x ${order['food_name']}',
                              style: const TextStyle(fontWeight: FontWeight.bold),
                            ),
                            subtitle: Text(
                              'Customer: ${order['customer_name'] ?? "Student"} • ${order['student_id'] ?? ""}\nTotal: ₱${order['total']}',
                            ),
                            // Dropdown para pumili ang Staff ng status: Queue, Preparing, Ready, Claimed + Delete button
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                  decoration: BoxDecoration(
                                    // Banayad na background base sa status color
                                    color: statusColor.withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(8),
                                    // Border color base sa status color
                                    border: Border.all(color: statusColor.withValues(alpha: 0.5)),
                                  ),
                                  child: currentStatus == 'Claimed'
                                      ? Text(
                                          'Claimed',
                                          style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 13,
                                            color: statusColor,
                                          ),
                                        )
                                      : DropdownButtonHideUnderline(
                                          child: DropdownButton<String>(
                                            value: currentStatus,
                                            isDense: true,
                                            // Kulay ng dropdown arrow at text base sa napiling status
                                            iconEnabledColor: statusColor,
                                            style: TextStyle(
                                              fontWeight: FontWeight.bold,
                                              fontSize: 13,
                                              color: statusColor,
                                            ),
                                            items: _statusOptions.map((status) {
                                              return DropdownMenuItem<String>(
                                                value: status,
                                                child: Text(
                                                  status,
                                                  style: TextStyle(
                                                    fontWeight: FontWeight.bold,
                                                    color: _statusColor(status),
                                                  ),
                                                ),
                                              );
                                            }).toList(),
                                            onChanged: (newStatus) {
                                              if (newStatus != null && newStatus != currentStatus) {
                                                updateStatus(order['id'], newStatus);
                                              }
                                            },
                                          ),
                                        ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    );
            },
          ),

          // TAB 2: Manage Menu mula sa Supabase o SQLite (sariling paninda lang ng staff account)
          StreamBuilder<List<Map<String, dynamic>>>(
            stream: _menuStream,
            builder: (context, snapshot) {
              if (!snapshot.hasError && snapshot.hasData) {
                _syncStaffMenuToCache(snapshot.data!);
              }

              final cachedStaffMenu = _cachedStaffMenu;

              if (_isMenuCheckingOnline &&
                  !snapshot.hasData &&
                  !snapshot.hasError &&
                  cachedStaffMenu.isEmpty) {
                return const Center(
                  child: CircularProgressIndicator(
                    // Kulay brown habang naglo-load
                    color: Color(0xFF9E7356),
                  ),
                );
              }

              final menu = cachedStaffMenu;
              if (menu.isEmpty) {
                return const Center(
                  child: Text(
                    'No menu items in your store yet.\nTap + Add Menu to add one.',
                    textAlign: TextAlign.center,
                  ),
                );
              }

              return ListView.builder(
                padding: const EdgeInsets.only(bottom: 80),
                itemCount: menu.length,
                itemBuilder: (context, index) {
                  final item = menu[index];
                  final isAvailable = item['is_available'] ?? true;
                  final description = (item['description'] ?? '') as String;

                  return Card(
                    margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    // Puti kapag available, light grey kapag out of stock
                    color: isAvailable ? Colors.white : Colors.grey.shade50,
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      leading: Opacity(
                        opacity: isAvailable ? 1.0 : 0.4,
                        child: buildDishImage(
                          imageUrl: item['image_url'],
                          width: 55,
                          height: 55,
                        ),
                      ),
                      title: Row(
                        children: [
                          Expanded(
                            child: Text(
                              item['name'] ?? '',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: isAvailable ? Colors.black87 : Colors.grey.shade600,
                              ),
                            ),
                          ),
                          if (!isAvailable)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                // Light red na background para sa Out of Stock badge
                                color: Colors.red.shade50,
                                borderRadius: BorderRadius.circular(4),
                                border: Border.all(color: Colors.red.shade300),
                              ),
                              child: const Text(
                                'OUT OF STOCK',
                                style: TextStyle(
                                  // Kulay pula para sa text ng badge
                                  color: Colors.red,
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                        ],
                      ),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (description.isNotEmpty)
                            Text(
                              description,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                // Kulay abo para sa description text
                                color: Colors.grey.shade600,
                              ),
                            ),
                          Text('₱${item['price']}'),
                        ],
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          // Edit button para baguhin ang picture, pangalan, description, o presyo
                          IconButton(
                            // Warm caramel brown para sa edit icon
                            icon: const Icon(Icons.edit_outlined, color: Color(0xFF9E7356)),
                            tooltip: 'Edit Menu',
                            onPressed: () => showMenuFormDialog(existingItem: item),
                          ),
                          // Toggle kung Available (berde) o Out of Stock (pula)
                          IconButton(
                            icon: Icon(
                              isAvailable
                                  ? Icons.check_circle_outline
                                  : Icons.remove_circle_outline,
                              // Berde kapag available, pula kapag out of stock
                              color: isAvailable ? Colors.green : Colors.red,
                            ),
                            tooltip: isAvailable
                                ? 'In Stock (Click to mark Out of Stock)'
                                : 'Out of Stock (Click to mark In Stock)',
                            onPressed: () async {
                              final messenger = ScaffoldMessenger.of(context);
                              try {
                                await supabase
                                    .from('menu_items')
                                    .update({'is_available': !isAvailable})
                                    .eq('id', item['id'])
                                    .timeout(const Duration(seconds: 3));
                              } catch (_) {}
                              // I-update din sa local SQLite / cache para updated kahit offline
                              for (final m in cachedMenuItems) {
                                if (m['id'] == item['id']) {
                                  m['is_available'] = !isAvailable;
                                }
                              }
                              await saveLocalMenu(cachedMenuItems);

                              if (!mounted) return;
                              setState(() {});
                              messenger.showSnackBar(
                                SnackBar(
                                  content: Text(
                                    !isAvailable
                                        ? '${item['name']} is now available again'
                                        : '${item['name']} marked as Out of Stock',
                                  ),
                                  duration: const Duration(seconds: 2),
                                ),
                              );
                            },
                          ),
                          // Delete button para tanggalin ang pagkain sa menu
                          IconButton(
                            // Kulay pula para sa delete icon
                            icon: const Icon(Icons.delete_outline, color: Colors.red),
                            tooltip: 'Delete Menu',
                            onPressed: () => confirmDeleteMenu(item),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ],
      ),
    );
  }
}
