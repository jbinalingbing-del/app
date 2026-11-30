import 'package:flutter/material.dart';
import 'image_widget.dart';

// COMMENT: temporary list ng orders, papalitan natin ng Supabase
final List<Map<String, dynamic>> orders = [];

class OrdersPage extends StatefulWidget {
  const OrdersPage({super.key});

  @override
  State<OrdersPage> createState() => _OrdersPageState();
}

class _OrdersPageState extends State<OrdersPage> {
  // UPDATE: edit quantity (Pag-edit ng dami ng order sa listahan)
  void editOrder(int index) {
    int qty = orders[index]['quantity'];

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text('Edit ${orders[index]['name']}'),
          content: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Bawas dami ng order
              IconButton(
                onPressed: qty > 1 ? () => setDialogState(() => qty--) : null,
                icon: const Icon(Icons.remove_circle_outline),
              ),
              Text('$qty', style: const TextStyle(fontSize: 22)),
              // Dagdag dami ng order
              IconButton(
                onPressed: () => setDialogState(() => qty++),
                icon: const Icon(Icons.add_circle_outline),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                setState(() {
                  orders[index]['quantity'] = qty;
                  // Calculation ng bagong total: dami x presyo
                  orders[index]['total'] = qty * orders[index]['price'];
                });
                Navigator.pop(context);
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }

  // DELETE: cancel order
  void cancelOrder(int index) {
    setState(() => orders.removeAt(index));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Order cancelled')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // HEADER
      appBar: AppBar(
        // Header background color
        backgroundColor: Colors.orange,
        title: const Text('My Orders'),
      ),
      body: orders.isEmpty
          ? const Center(child: Text('No orders yet'))
          : ListView.builder(
              itemCount: orders.length,
              itemBuilder: (context, index) {
                final order = orders[index];
                final isPending = order['status'] == 'Pending';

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
                    title: Text('${order['quantity']} x ${order['name']}'),
                    subtitle: Text('Total: ₱${order['total']}  |  ${order['status']}'),
                    // COMMENT: edit at cancel, Pending lang
                    trailing: isPending
                        ? Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                icon: const Icon(Icons.edit),
                                onPressed: () => editOrder(index),
                              ),
                              IconButton(
                                // Pulang kulay para sa cancel/delete icon ng order
                                icon: const Icon(Icons.delete, color: Colors.red),
                                onPressed: () => cancelOrder(index),
                              ),
                            ],
                          )
                        : null,
                  ),
                );
              },
            ),
    );
  }
}