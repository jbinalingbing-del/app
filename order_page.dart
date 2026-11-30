import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'image_widget.dart';
import 'orders_page.dart';
import 'profile_page.dart';

class OrderPage extends StatefulWidget {
  final String name;
  final int price;
  final String? image;
  final Uint8List? imageBytes;

  const OrderPage({
    super.key,
    required this.name,
    required this.price,
    this.image,
    this.imageBytes,
  });

  @override
  State<OrderPage> createState() => _OrderPageState();
}

class _OrderPageState extends State<OrderPage> {
  // Dito nakatago kung ilang piraso ang o-orderin (nagsisimula sa 1)
  int quantity = 1;

  @override
  Widget build(BuildContext context) {
    // Total price calculation: presyo x dami
    final total = widget.price * quantity;
    final hasImage = (widget.imageBytes != null && widget.imageBytes!.isNotEmpty) ||
        (widget.image != null && widget.image!.isNotEmpty);

    return Scaffold(
      // HEADER
      appBar: AppBar(
        // Header background color
        backgroundColor: Colors.orange,
        title: const Text('Place Order'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (hasImage) ...[
              buildDishImage(
                imageUrl: widget.image,
                imageBytes: widget.imageBytes,
                width: double.infinity,
                height: 180,
                borderRadius: 12,
              ),
              const SizedBox(height: 16),
            ],
            Text(
              widget.name,
              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),
            Text('₱${widget.price} each'),
            const SizedBox(height: 24),

            // Quantity controls
            Row(
              children: [
                // Minus button
                IconButton(
                  onPressed: quantity > 1
                      ? () => setState(() => quantity--)
                      : null,
                  icon: const Icon(Icons.remove_circle_outline),
                ),
                Text('$quantity', style: const TextStyle(fontSize: 22)),

                // Plus button: nagdadagdag ng quantity at nag-uupdate ng total
                IconButton(
                  onPressed: () => setState(() => quantity++),
                  icon: const Icon(Icons.add_circle_outline),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Display ng total
            Text(
              'Total: ₱$total',
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const Spacer(),

            // Button para mag-place ng order
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                // Kulay orange para sa Place Order button
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.orange,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: () {
                  orders.add({
                    'name': widget.name,
                    'price': widget.price,
                    'quantity': quantity,
                    'total': total,
                    'status': 'Pending',
                    'image': widget.image,
                    'imageBytes': widget.imageBytes,
                    'customerName': currentStudentProfile['name'],
                    'studentId': currentStudentProfile['studentId'],
                    'course': currentStudentProfile['course'],
                  });
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Ordered $quantity x ${widget.name}')),
                  );
                  Navigator.pop(context);
                },
                child: const Text('Place Order'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
