import 'package:flutter/material.dart';
import 'image_widget.dart';
import 'login_page.dart';
import 'orders_page.dart';

class StaffPage extends StatefulWidget {
  const StaffPage({super.key});

  @override
  State<StaffPage> createState() => _StaffPageState();
}

class _StaffPageState extends State<StaffPage> {
  // UPDATE: palitan ang status
  void updateStatus(int index, String status) {
    setState(() => orders[index]['status'] = status);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // HEADER
      appBar: AppBar(
        // Header background color
        backgroundColor: Colors.orange,
        title: const Text('Staff - All Orders'),
        actions: [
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
      body: orders.isEmpty
          ? const Center(child: Text('No incoming orders'))
          : ListView.builder(
              itemCount: orders.length,
              itemBuilder: (context, index) {
                final order = orders[index];
                final status = order['status'];

                return Card(
                  margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    leading: buildDishImage(
                      imageUrl: order['image'],
                      imageBytes: order['imageBytes'],
                      width: 50,
                      height: 50,
                    ),
                    title: Text(
                      '${order['quantity']} x ${order['name']}',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: Text(
                      'Customer: ${order['customerName'] ?? "Student"} • ${order['studentId'] ?? ""}\nTotal: ₱${order['total']}  |  $status',
                    ),
                    // COMMENT: lalabas lang ang button na kailangan
                    trailing: status == 'Pending'
                        ? ElevatedButton(
                            onPressed: () => updateStatus(index, 'Preparing'),
                            child: const Text('Preparing'),
                          )
                        : status == 'Preparing'
                            ? ElevatedButton(
                                onPressed: () => updateStatus(index, 'Ready'),
                                child: const Text('Ready'),
                              )
                            // Berdeng check icon kapag ready na ang order
                            : const Icon(Icons.check_circle, color: Colors.green),
                  ),
                );
              },
            ),
    );
  }
}