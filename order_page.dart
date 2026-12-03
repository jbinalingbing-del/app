import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'image_widget.dart';
import 'profile_page.dart';
import 'supabase_service.dart';

class OrderPage extends StatefulWidget {
  final String name;
  final String description;
  final int price;
  final String? image;
  final Uint8List? imageBytes;
  final String staffEmail;
  final String storeName;

  const OrderPage({
    super.key,
    required this.name,
    this.description = '',
    required this.price,
    this.image,
    this.imageBytes,
    this.staffEmail = '',
    this.storeName = '',
  });

  @override
  State<OrderPage> createState() => _OrderPageState();
}

class _OrderPageState extends State<OrderPage> {
  // Dito nakatago kung ilang piraso ang o-orderin (nagsisimula sa 1)
  int quantity = 1;
  bool _isSubmitting = false;

  // I-save o pagsamahin ang order ng parehong estudyante sa Supabase 'orders' table
  Future<void> _submitOrder(int total) async {
    setState(() => _isSubmitting = true);

    try {
      final customerEmail = (currentStudentProfile['email'] ?? '') as String;

      // I-check kung may existing 'Queue' (o 'Pending') order na ang estudyante para sa parehong pagkain sa parehong tindahan
      // Para hindi magkahiwalay ang 1x Chicken Adobo at 2x Chicken Adobo kung iisang student lang
      final existingOrder = await supabase
          .from('orders')
          .select()
          .eq('customer_email', customerEmail)
          .eq('food_name', widget.name)
          .eq('staff_email', widget.staffEmail)
          .inFilter('status', ['Queue', 'Pending'])
          .maybeSingle();

      if (existingOrder != null) {
        // Kung mayroon na, pagsamahin ang dami (quantity) at i-compute ulit ang total price
        final int newQuantity = (existingOrder['quantity'] as int) + quantity;
        final int newTotal = newQuantity * widget.price;

        await supabase.from('orders').update({
          'quantity': newQuantity,
          'total': newTotal,
        }).eq('id', existingOrder['id']);

        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Updated ${widget.name} order to $newQuantity x'),
            // Kulay berde para sa matagumpay na dagdag ng order
            backgroundColor: Colors.green,
          ),
        );
      } else {
        // Kung wala pa, gumawa ng bagong order row na may 'Queue' status at ipasa sa tamang tindahan
        await supabase.from('orders').insert({
          'food_name': widget.name,
          'price': widget.price,
          'quantity': quantity,
          'total': total,
          'status': 'Queue',
          'image_url': widget.image ?? '',
          'customer_name': currentStudentProfile['name'] ?? 'Student',
          'customer_email': customerEmail,
          'student_id': currentStudentProfile['studentId'] ?? '',
          'course': currentStudentProfile['course'] ?? '',
          'staff_email': widget.staffEmail,
          'store_name': widget.storeName,
        });

        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Ordered $quantity x ${widget.name}'),
            // Kulay berde para sa matagumpay na order
            backgroundColor: Colors.green,
          ),
        );
      }

      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSubmitting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Hindi nai-submit ang order: $e'),
          // Kulay pula kapag nag-error ang pag-save sa Supabase
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    // Total price calculation: presyo x dami
    final total = widget.price * quantity;
    final hasImage = (widget.imageBytes != null && widget.imageBytes!.isNotEmpty) ||
        (widget.image != null && widget.image!.isNotEmpty);

    return Scaffold(
      // HEADER
      appBar: AppBar(
        // Header background color (orange)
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
            if (widget.storeName.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                widget.storeName,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  // Kulay orange para sa pangalan ng tindahan
                  color: Colors.orange.shade700,
                ),
              ),
            ],
            if (widget.description.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                widget.description,
                style: TextStyle(
                  fontSize: 14,
                  // Kulay abo para sa description ng pagkain
                  color: Colors.grey.shade600,
                ),
              ),
            ],
            const SizedBox(height: 6),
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
                onPressed: _isSubmitting ? null : () => _submitOrder(total),
                child: _isSubmitting
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          // Kulay puting spinner habang nagsu-submit
                          color: Colors.white,
                          strokeWidth: 2.5,
                        ),
                      )
                    : const Text(
                        'Place Order',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          // Kulay puting text ng Place Order button
                          color: Colors.white,
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
