import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'image_widget.dart';
import 'login_page.dart';
import 'supabase_service.dart';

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

  // Streams para live na mag-update ang sariling Orders at sariling Menu ng tindahan mula sa Supabase
  late final Stream<List<Map<String, dynamic>>> _ordersStream = supabase
      .from('orders')
      .stream(primaryKey: ['id'])
      .eq('staff_email', currentStaffProfile['email'] ?? '')
      .order('id', ascending: false);

  late final Stream<List<Map<String, dynamic>>> _menuStream = supabase
      .from('menu_items')
      .stream(primaryKey: ['id'])
      .eq('staff_email', currentStaffProfile['email'] ?? '')
      .order('id', ascending: true);

  @override
  void initState() {
    super.initState();
    // Dalawang tab para sa Staff: Orders (0) at Manage Menu (1)
    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(() {
      setState(() {});
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  // Palitan ang status ng order sa Supabase gamit ang Dropdown (Queue, Preparing, Ready)
  Future<void> updateStatus(int orderId, String status) async {
    await supabase.from('orders').update({'status': status}).eq('id', orderId);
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
      default:
        // Kulay orange kapag nasa Queue pa
        return Colors.orange;
    }
  }

  // Mag-add ng bagong menu item papunta sa Supabase (Staff lang ang makakagawa)
  void showAddMenuDialog() {
    final nameController = TextEditingController();
    final descController = TextEditingController();
    final priceController = TextEditingController();
    Uint8List? pickedBytes;
    bool isSaving = false;

    showDialog(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => Dialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          // Puting background para malinis tingnan ang Add Menu popup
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
                    const Text(
                      'Add New Menu Item',
                      style: TextStyle(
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
                              content: Text('Hindi mabuksan ang picture: $e'),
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
                          // Light orange na background ng photo picker box
                          color: Colors.orange.shade50,
                          borderRadius: BorderRadius.circular(12),
                          // Light orange na border sa paligid ng box
                          border: Border.all(color: Colors.orange.shade200, width: 1.5),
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
                                      'Hindi ma-preview ang picture format na ito',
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
                            : Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: const [
                                  // Kulay orange para sa camera icon
                                  Icon(Icons.add_a_photo, size: 40, color: Colors.orange),
                                  SizedBox(height: 8),
                                  Text(
                                    'Tap to choose photo from gallery',
                                    // Kulay orange para sa text guide
                                    style: TextStyle(color: Colors.orange, fontWeight: FontWeight.w600),
                                  ),
                                ],
                              ),
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Food name input
                    TextField(
                      controller: nameController,
                      decoration: const InputDecoration(
                        labelText: 'Food Name',
                        hintText: 'e.g. Chicken Adobo',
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
                      decoration: const InputDecoration(
                        labelText: 'Price',
                        prefixText: '₱ ',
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
                          // Kulay orange na background ng Add button
                          style: ElevatedButton.styleFrom(backgroundColor: Colors.orange),
                          onPressed: isSaving
                              ? null
                              : () async {
                                  final name = nameController.text.trim();
                                  final description = descController.text.trim();
                                  final priceText = priceController.text.trim();

                                  if (name.isEmpty || priceText.isEmpty) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(content: Text('Please fill out name and price')),
                                    );
                                    return;
                                  }

                                  final price = int.tryParse(priceText);
                                  if (price == null) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(content: Text('Please enter a valid price')),
                                    );
                                    return;
                                  }

                                  setDialogState(() => isSaving = true);

                                  try {
                                    String imageUrl = '';
                                    // Kung may piniling photo, i-upload muna sa Supabase Storage
                                    if (pickedBytes != null) {
                                      imageUrl = await uploadImageToSupabase(pickedBytes!, 'menu');
                                    }

                                    // I-insert ang bagong pagkain (kasama ang description at may-ari ng tindahan) sa Supabase
                                    await supabase.from('menu_items').insert({
                                      'name': name,
                                      'description': description,
                                      'price': price,
                                      'image_url': imageUrl,
                                      'is_available': true,
                                      'staff_email': currentStaffProfile['email'] ?? '',
                                      'store_name': currentStaffProfile['storeName'] ?? '',
                                    });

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
                                  } catch (e) {
                                    setDialogState(() => isSaving = false);
                                    if (!mounted) return;
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text('Hindi nai-save ang menu: $e'),
                                        // Kulay pula para sa error notification
                                        backgroundColor: Colors.red,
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
                              // Kulay puting text ng Add button
                              : const Text('Add', style: TextStyle(color: Colors.white)),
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
        content: Text('Sigurado ka bang gusto mong tanggalin ang "$itemName" sa menu?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            // Pulang background para sa Delete confirmation button
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () async {
              await supabase.from('menu_items').delete().eq('id', item['id']);
              if (!dialogContext.mounted) return;
              Navigator.pop(dialogContext);
              if (!mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Deleted "$itemName" from menu')),
              );
            },
            // Kulay puting text sa ibabaw ng pulang button
            child: const Text('Delete', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final storeName = (currentStaffProfile['storeName'] ?? '').toString().trim();

    return Scaffold(
      // Header ng Staff Dashboard
      appBar: AppBar(
        // Header background color (orange)
        backgroundColor: Colors.orange,
        title: Text(storeName.isNotEmpty ? storeName : 'Staff Dashboard'),
        actions: [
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
              // Kulay orange na background ng '+ Add Menu' button
              backgroundColor: Colors.orange,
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
              if (snapshot.hasError) {
                return Center(
                  child: Text('Error sa pag-load ng orders: ${snapshot.error}'),
                );
              }

              if (!snapshot.hasData) {
                return const Center(
                  child: CircularProgressIndicator(
                    // Kulay orange habang naglo-load
                    color: Colors.orange,
                  ),
                );
              }

              final orders = snapshot.data!;
              if (orders.isEmpty) {
                return const Center(child: Text('No incoming orders'));
              }

              return ListView.builder(
                itemCount: orders.length,
                itemBuilder: (context, index) {
                  final order = orders[index];
                  // Kung lumang 'Pending' ang status, ituring bilang 'Queue'
                  final rawStatus = (order['status'] ?? 'Queue') as String;
                  final currentStatus = _statusOptions.contains(rawStatus)
                      ? rawStatus
                      : 'Queue';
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
                      // Dropdown para pumili ang Staff ng status: Queue, Preparing, o Ready
                      trailing: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                        decoration: BoxDecoration(
                          // Banayad na background base sa status color
                          color: statusColor.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(8),
                          // Border color base sa status color
                          border: Border.all(color: statusColor.withValues(alpha: 0.5)),
                        ),
                        child: DropdownButtonHideUnderline(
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
                    ),
                  );
                },
              );
            },
          ),

          // TAB 2: Manage Menu mula sa Supabase (Add, Delete, at In Stock / Out of Stock toggle)
          StreamBuilder<List<Map<String, dynamic>>>(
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
                    // Kulay orange habang naglo-load
                    color: Colors.orange,
                  ),
                );
              }

              final menu = snapshot.data!;
              if (menu.isEmpty) {
                return const Center(
                  child: Text(
                    'Wala ka pang menu sa tindahan mo.\nPindutin ang + Add Menu para magdagdag.',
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
                              await supabase
                                  .from('menu_items')
                                  .update({'is_available': !isAvailable})
                                  .eq('id', item['id']);

                              if (!mounted) return;
                              messenger.showSnackBar(
                                SnackBar(
                                  content: Text(
                                    !isAvailable
                                        ? 'Available na ulit ang ${item['name']}'
                                        : 'Na-mark na Out of Stock ang ${item['name']}',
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
