import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'image_widget.dart';
import 'login_page.dart';
import 'order_page.dart';
import 'orders_page.dart';
import 'profile_page.dart';
import 'staff_page.dart';

// Temporary data lang, papalitan natin ng Supabase
final List<Map<String, dynamic>> menu = [
  {
    'name': 'Chicken Adobo',
    'price': 60,
    'image': '',
    'imageBytes': null,
    'isAvailable': true,
  },
  {
    'name': 'Pork Sinigang',
    'price': 65,
    'image': '',
    'imageBytes': null,
    'isAvailable': true,
  },
  {
    'name': 'Fried Chicken',
    'price': 55,
    'image': '',
    'imageBytes': null,
    'isAvailable': true,
  },
  {
    'name': 'Pancit Canton',
    'price': 35,
    'image': '',
    'imageBytes': null,
    'isAvailable': true,
  },
  {
    'name': 'Hotdog Sandwich',
    'price': 25,
    'image': '',
    'imageBytes': null,
    'isAvailable': false,
  },
  {
    'name': 'Iced Tea',
    'price': 20,
    'image': '',
    'imageBytes': null,
    'isAvailable': true,
  },
];

class MenuPage extends StatefulWidget {
  const MenuPage({super.key});

  @override
  State<MenuPage> createState() => _MenuPageState();
}

class _MenuPageState extends State<MenuPage> {
  final ImagePicker _picker = ImagePicker();

  // Mag-add ng bagong menu item
  void showAddMenuDialog() {
    final nameController = TextEditingController();
    final priceController = TextEditingController();
    Uint8List? pickedBytes;

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Add New Menu Item'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Preview ng napiling image
                GestureDetector(
                  onTap: () async {
                    final picked = await _picker.pickImage(
                      source: ImageSource.gallery,
                      maxWidth: 800,
                      maxHeight: 800,
                      imageQuality: 85,
                    );
                    if (picked != null) {
                      final bytes = await picked.readAsBytes();
                      setDialogState(() {
                        pickedBytes = bytes;
                      });
                    }
                  },
                  child: Container(
                    height: 140,
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: Colors.orange.shade50,
                      borderRadius: BorderRadius.circular(12),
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
                            ),
                          )
                        : Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: const [
                              Icon(Icons.add_a_photo, size: 40, color: Colors.orange),
                              SizedBox(height: 8),
                              Text(
                                'Tap to choose photo from gallery',
                                style: TextStyle(color: Colors.orange, fontWeight: FontWeight.w600),
                              ),
                            ],
                          ),
                  ),
                ),
                const SizedBox(height: 12),

                // Food name
                TextField(
                  controller: nameController,
                  decoration: const InputDecoration(
                    labelText: 'Food Name',
                    hintText: 'e.g. Pork Sisig',
                  ),
                ),
                const SizedBox(height: 12),

                // Price
                TextField(
                  controller: priceController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Price',
                    prefixText: '₱ ',
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: Colors.orange),
              onPressed: () {
                final name = nameController.text.trim();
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

                setState(() {
                  menu.add({
                    'name': name,
                    'price': price,
                    'image': '',
                    'imageBytes': pickedBytes,
                    'isAvailable': true,
                  });
                });

                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Added "$name" to menu')),
                );
              },
              child: const Text('Add', style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }

  // Tanggalin ang menu item
  void confirmDeleteMenu(int index) {
    final itemName = menu[index]['name'];

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Menu Item'),
        content: Text('Sigurado ka bang gusto mong tanggalin ang "$itemName" sa menu?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () {
              setState(() {
                menu.removeAt(index);
              });
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Deleted "$itemName" from menu')),
              );
            },
            child: const Text('Delete', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // Header
      appBar: AppBar(
        backgroundColor: Colors.orange,
        title: const Text('CanteenGo Menu'),
        actions: [
          // Profile button
          IconButton(
            icon: CircleAvatar(
              radius: 14,
              backgroundColor: Colors.white,
              backgroundImage: currentStudentProfile['imageBytes'] != null
                  ? MemoryImage(currentStudentProfile['imageBytes']!)
                  : null,
              child: currentStudentProfile['imageBytes'] == null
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
          // My Orders
          IconButton(
            icon: const Icon(Icons.receipt_long),
            tooltip: 'My Orders',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const OrdersPage()),
              );
            },
          ),
          // Staff
          IconButton(
            icon: const Icon(Icons.storefront),
            tooltip: 'Staff',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const StaffPage()),
              );
            },
          ),
          // Logout button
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
      floatingActionButton: FloatingActionButton.extended(
        onPressed: showAddMenuDialog,
        backgroundColor: Colors.orange,
        icon: const Icon(Icons.add, color: Colors.white),
        label: const Text('Add Menu', style: TextStyle(color: Colors.white)),
      ),
      body: menu.isEmpty
          ? const Center(child: Text('No menu items available'))
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Greeting banner para sa estudyante
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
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
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                // Kulay orange para sa pangalan ng estudyante
                                color: Colors.orange,
                              ),
                            ),
                            Text(
                              'ID: ${currentStudentProfile['studentId']} • ${currentStudentProfile['course']}',
                              style: TextStyle(
                                fontSize: 12,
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
                // Menu list
                Expanded(
                  child: ListView.builder(
                    padding: const EdgeInsets.only(bottom: 80),
                    itemCount: menu.length,
                    itemBuilder: (context, index) {
                final item = menu[index];
                final isAvailable = item['isAvailable'] ?? true;

                return Card(
                  margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  color: isAvailable ? Colors.white : Colors.grey.shade50,
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    // Kapag out of stock, medyo madilim ang picture at may block icon
                    leading: Stack(
                      children: [
                        Opacity(
                          // Kapag available: buo ang kulay (1.0). Kapag ubos na: malabo (0.4)
                          opacity: isAvailable ? 1.0 : 0.4,
                          child: buildDishImage(
                            imageUrl: item['image'],
                            imageBytes: item['imageBytes'],
                            width: 55,
                            height: 55,
                          ),
                        ),
                        // Madilim na overlay at block icon kapag out of stock
                        if (!isAvailable)
                          Positioned.fill(
                            child: Container(
                              decoration: BoxDecoration(
                                color: Colors.black38,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              alignment: Alignment.center,
                              child: const Icon(
                                Icons.block,
                                color: Colors.white,
                                size: 24,
                              ),
                            ),
                          ),
                      ],
                    ),
                    title: Row(
                      children: [
                        Expanded(
                          child: Text(
                            item['name'],
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: isAvailable ? Colors.black87 : Colors.grey.shade600,
                            ),
                          ),
                        ),
                        // Pulang Out of Stock badge sa tabi ng pangalan
                        if (!isAvailable)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              // Light red background para sa badge
                              color: Colors.red.shade50,
                              borderRadius: BorderRadius.circular(4),
                              border: Border.all(color: Colors.red.shade300),
                            ),
                            child: const Text(
                              'OUT OF STOCK',
                              style: TextStyle(
                                color: Colors.red,
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                      ],
                    ),
                    subtitle: Text(
                      '₱${item['price']}',
                      style: TextStyle(
                        color: isAvailable ? Colors.black54 : Colors.grey.shade400,
                      ),
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // Button para i-toggle ng staff kung may tinda pa o ubos na
                        IconButton(
                          icon: Icon(
                            // Berde kapag available, pula kapag out of stock
                            isAvailable ? Icons.check_circle_outline : Icons.remove_circle_outline,
                            color: isAvailable ? Colors.green : Colors.red,
                          ),
                          tooltip: isAvailable ? 'In Stock (Click to mark Out of Stock)' : 'Out of Stock (Click to mark In Stock)',
                          onPressed: () {
                            setState(() {
                              item['isAvailable'] = !isAvailable;
                            });
                            ScaffoldMessenger.of(context).showSnackBar(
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
                        // Delete button
                        IconButton(
                          icon: const Icon(Icons.delete_outline, color: Colors.red),
                          tooltip: 'Delete Menu',
                          onPressed: () => confirmDeleteMenu(index),
                        ),
                        // Order button: kulay orange kung available, kulay abo kung out of stock
                        IconButton(
                          icon: Icon(
                            Icons.add_circle,
                            color: isAvailable ? Colors.orange : Colors.grey.shade400,
                          ),
                          tooltip: isAvailable ? 'Order' : 'Out of Stock',
                          onPressed: isAvailable
                              ? () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (context) => OrderPage(
                                        name: item['name'],
                                        price: item['price'],
                                        image: item['image'],
                                        imageBytes: item['imageBytes'],
                                      ),
                                    ),
                                  );
                                }
                              // Babala kapag pinindot kahit out of stock
                              : () {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text('Pasensya na, ubos na po ang ${item['name']}!'),
                                      backgroundColor: Colors.red.shade700,
                                    ),
                                  );
                                },
                        ),
                      ],
                    ),
                    // Kapag pinindot ang card: bawal kung out of stock
                    onTap: () {
                      if (!isAvailable) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('Pasensya na, ubos na po ang ${item['name']}!'),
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
                            price: item['price'],
                            image: item['image'],
                            imageBytes: item['imageBytes'],
                          ),
                        ),
                      );
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
