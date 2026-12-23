import 'package:flutter/material.dart';
import '../widgets/image_widget.dart';
import 'profile_page.dart';
import '../services/supabase_service.dart';

class OrdersPage extends StatefulWidget {
  const OrdersPage({super.key});

  @override
  State<OrdersPage> createState() => _OrdersPageState();
}

class _OrdersPageState extends State<OrdersPage> {
  // Tandaan ang mga kaka-cancel na order ID para hindi bumalik habang nag-sync pa sa Supabase
  final Set<dynamic> _pendingDeletedOrderIds = {};

  // Kunin lang ang mga orders ng kasalukuyang naka-login na estudyante
  late final Stream<List<Map<String, dynamic>>> _ordersStream = supabase
      .from('orders')
      .stream(primaryKey: ['id'])
      .eq('customer_email', currentStudentProfile['email'] ?? '')
      .order('id', ascending: false);

  @override
  void initState() {
    super.initState();
    // I-sync ang pending offline orders pag may WiFi na
    syncPendingData().then((_) {
      if (mounted) setState(() {});
    });

    // Fast REST fetch para lumabas agad ang orders kahit nagco-connect pa ang stream
    final email = (currentStudentProfile['email'] ?? '').toString().trim().toLowerCase();
    if (email.isNotEmpty) {
      supabase
          .from('orders')
          .select()
          .eq('customer_email', email)
          .order('id', ascending: false)
          .timeout(const Duration(seconds: 3))
          .then((data) async {
        await saveLocalStudentOrders(List<Map<String, dynamic>>.from(data));
        if (mounted) setState(() {});
      }).catchError((_) {});
    }
  }

  // Kulay ng status badge para sa student view
  Color _statusColor(String status) {
    switch (status) {
      case 'Preparing':
        // Kulay asul kapag inihahanda na
        return Colors.blue;
      case 'Ready':
        // Kulay berde kapag ready na kunin
        return Colors.green;
      case 'Claimed':
        // Kulay purple kapag nakuha/na-claim na
        return Colors.purple;
      default:
        // Kulay brown kapag nasa Queue pa
        return const Color.fromARGB(255, 196, 165, 153);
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
              // Kulay brown na Save button
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF9E7356)),
              onPressed: () async {
                final newTotal = qty * price;
                try {
                  await supabase
                      .from('orders')
                      .update({
                        'quantity': qty,
                        // Calculation ng bagong total: dami x presyo
                        'total': newTotal,
                      })
                      .eq('id', order['id'])
                      .timeout(const Duration(seconds: 3));
                } catch (_) {
                  // Offline demo fallback: i-update sa local orders cache
                  for (final o in cachedStudentOrders) {
                    if (o['id'] == order['id']) {
                      o['quantity'] = qty;
                      o['total'] = newTotal;
                    }
                  }
                  cachedStaffOrders = List<Map<String, dynamic>>.from(cachedStudentOrders);
                  await saveLocalStudentOrders(cachedStudentOrders);
                }

                if (!dialogContext.mounted) return;
                Navigator.pop(dialogContext);
                if (mounted) setState(() {});
              },
              // Kulay puting text ng Save button
              child: const Text('Save', style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }

  // Warning popup bago mag-cancel / delete ng order
  void confirmCancelOrder(Map<String, dynamic> order) {
    final foodName = order['food_name'] ?? 'this order';
    final qty = order['quantity'] ?? 1;

    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Cancel Order'),
        content: Text('Are you sure you want to cancel "$qty x $foodName"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('No'),
          ),
          ElevatedButton(
            // Pulang background para sa Delete/Cancel confirmation button
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () {
              Navigator.pop(dialogContext);
              cancelOrder(order);
            },
            child: const Text('Delete', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  // DELETE: instant cancel order sa UI at local cache, tapos i-sync sa Supabase sa background
  Future<void> cancelOrder(Map<String, dynamic> order) async {
    final messenger = ScaffoldMessenger.of(context);
    final id = order['id'];
    _pendingDeletedOrderIds.add(id);
    globalPendingDeletedOrderIds.add(id);
    cachedStudentOrders.removeWhere((o) => o['id'] == id);
    cachedStaffOrders = List<Map<String, dynamic>>.from(cachedStudentOrders);
    setState(() {});
    messenger.showSnackBar(
      const SnackBar(content: Text('Order cancelled')),
    );

    saveLocalStudentOrders(cachedStudentOrders);
    supabase
        .from('orders')
        .delete()
        .eq('id', id)
        .timeout(const Duration(seconds: 3))
        .then((_) {})
        .catchError((_) {});
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      // HEADER
      appBar: AppBar(
        // Warm caramel brown header bar
        backgroundColor: const Color(0xFF9E7356),
        title: const Text('My Orders'),
      ),
      body: StreamBuilder<List<Map<String, dynamic>>>(
        initialData: cachedStudentOrders.isNotEmpty ? cachedStudentOrders : null,
        stream: _ordersStream,
        builder: (context, snapshot) {
          if (!snapshot.hasError && snapshot.hasData) {
            saveLocalStudentOrders(snapshot.data!);
          }

          final email = (currentStudentProfile['email'] ?? '')
              .toString()
              .trim()
              .toLowerCase();
          final cachedForStudent = cachedStudentOrders
              .where((o) =>
                  (o['customer_email'] ?? '').toString().trim().toLowerCase() ==
                  email)
              .toList();

          if (!snapshot.hasData && !snapshot.hasError && cachedForStudent.isEmpty) {
            return const Center(
              child: CircularProgressIndicator(
                // Warm caramel brown habang naglo-load ng orders
                color: Color(0xFF9E7356),
              ),
            );
          }

          final remoteOrders = (!snapshot.hasError && snapshot.hasData)
              ? snapshot.data!
                  .where((o) => !_pendingDeletedOrderIds.contains(o['id']))
                  .toList()
              : <Map<String, dynamic>>[];
          final pendingForStudent = cachedForStudent
              .where((o) =>
                  (o['pending_sync'] ?? 0) == 1 ||
                  (o['id'] is int && (o['id'] as int) >= 1000000000000))
              .toList();
          final orders = (!snapshot.hasError && snapshot.hasData)
              ? [...pendingForStudent, ...remoteOrders]
              : cachedForStudent;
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
                color: Colors.white,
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
                            // Warm caramel brown para sa pangalan ng tindahan
                            color: Color(0xFF9E7356),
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
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (displayStatus == 'Ready') ...[
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.purple,
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          onPressed: () async {
                            try {
                              await supabase
                                  .from('orders')
                                  .update({'status': 'Claimed'})
                                  .eq('id', order['id'])
                                  .timeout(const Duration(seconds: 3));
                            } catch (_) {
                              setState(() {
                                for (final o in cachedStudentOrders) {
                                  if (o['id'] == order['id']) o['status'] = 'Claimed';
                                }
                                cachedStaffOrders = List<Map<String, dynamic>>.from(cachedStudentOrders);
                              });
                              await saveLocalStudentOrders(cachedStudentOrders);
                            }
                            if (mounted) setState(() {});
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Order marked as Claimed!'),
                                backgroundColor: Colors.purple,
                              ),
                            );
                          },
                          child: const Text('Claim', style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold)),
                        ),
                        const SizedBox(width: 6),
                      ],
                      if (isEditable)
                        IconButton(
                          icon: const Icon(Icons.edit),
                          onPressed: () => editOrder(order),
                        ),
                      // Pwede nang i-delete kahit anong order (Queue, Preparing, o Ready)
                      IconButton(
                        // Pulang kulay para sa cancel/delete icon ng order
                        icon: const Icon(Icons.delete, color: Colors.red),
                        onPressed: () => confirmCancelOrder(order),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
