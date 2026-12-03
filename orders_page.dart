import 'package:flutter/material.dart';
import 'image_widget.dart';
import 'profile_page.dart';
import 'supabase_service.dart';

class OrdersPage extends StatefulWidget {
  const OrdersPage({super.key});

  @override
  State<OrdersPage> createState() => _OrdersPageState();
}

class _OrdersPageState extends State<OrdersPage> {
  // Kunin lang ang mga orders ng kasalukuyang naka-login na estudyante
  late final Stream<List<Map<String, dynamic>>> _ordersStream = supabase
      .from('orders')
      .stream(primaryKey: ['id'])
      .eq('customer_email', currentStudentProfile['email'] ?? '')
      .order('id', ascending: false);

  // Kulay ng status badge para sa student view
  Color _statusColor(String status) {
    switch (status) {
      case 'Preparing':
        // Kulay asul kapag inihahanda na
        return Colors.blue;
      case 'Ready':
        // Kulay berde kapag ready na kunin
        return Colors.green;
      default:
        // Kulay orange kapag nasa Queue pa
        return Colors.orange;
    }
  }

  // UPDATE: edit quantity sa Supabase (Pag-edit ng dami ng order)
  void editOrder(Map<String, dynamic> order) {
    int qty = order['quantity'];
    final int price = order['price'];

    showDialog(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: Text('Edit ${order['food_name']}'),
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
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              // Kulay orange na Save button
              style: ElevatedButton.styleFrom(backgroundColor: Colors.orange),
              onPressed: () async {
                final newTotal = qty * price;
                await supabase.from('orders').update({
                  'quantity': qty,
                  // Calculation ng bagong total: dami x presyo
                  'total': newTotal,
                }).eq('id', order['id']);

                if (!dialogContext.mounted) return;
                Navigator.pop(dialogContext);
              },
              // Kulay puting text ng Save button
              child: const Text('Save', style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }

  // DELETE: cancel order sa Supabase
  Future<void> cancelOrder(Map<String, dynamic> order) async {
    final messenger = ScaffoldMessenger.of(context);
    await supabase.from('orders').delete().eq('id', order['id']);
    if (!mounted) return;
    messenger.showSnackBar(
      const SnackBar(content: Text('Order cancelled')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // HEADER
      appBar: AppBar(
        // Header background color (orange)
        backgroundColor: Colors.orange,
        title: const Text('My Orders'),
      ),
      body: StreamBuilder<List<Map<String, dynamic>>>(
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
                // Kulay orange habang naglo-load ng orders
                color: Colors.orange,
              ),
            );
          }

          final orders = snapshot.data!;
          if (orders.isEmpty) {
            return const Center(child: Text('No orders yet'));
          }

          return ListView.builder(
            itemCount: orders.length,
            itemBuilder: (context, index) {
              final order = orders[index];
              final status = (order['status'] ?? 'Queue') as String;
              final displayStatus = status == 'Pending' ? 'Queue' : status;
              // Pwede lang i-edit o i-cancel hangga't nasa Queue pa
              final isEditable = displayStatus == 'Queue';
              final statusColor = _statusColor(displayStatus);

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
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if ((order['store_name'] ?? '').toString().isNotEmpty)
                        Text(
                          order['store_name'],
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            // Kulay orange para sa pangalan ng tindahan
                            color: Colors.orange.shade700,
                          ),
                        ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          Text('Total: ₱${order['total']}  •  '),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              // Banayad na kulay para sa status badge ng student
                              color: statusColor.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              displayStatus,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                // Kulay ng status text (orange/blue/green)
                                color: statusColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  trailing: isEditable
                      ? Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.edit),
                              onPressed: () => editOrder(order),
                            ),
                            IconButton(
                              // Pulang kulay para sa cancel/delete icon ng order
                              icon: const Icon(Icons.delete, color: Colors.red),
                              onPressed: () => cancelOrder(order),
                            ),
                          ],
                        )
                      : null,
                ),
              );
            },
          );
        },
      ),
    );
  }
}
