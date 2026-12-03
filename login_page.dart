import 'package:flutter/material.dart';
import 'menu_page.dart';
import 'profile_page.dart';
import 'register_page.dart';
import 'staff_page.dart';
import 'supabase_service.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  // Role: 'Student' o 'Staff'
  String _selectedRole = 'Student';
  bool _isPasswordHidden = true;
  bool _isLoading = false;

  // Login handler gamit ang Supabase 'accounts' table
  Future<void> _handleLogin() async {
    final email = _emailController.text.trim().toLowerCase();
    final password = _passwordController.text;

    if (email.isEmpty || password.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Pakilagay ang iyong Email at Password'),
          // Kulay pula na background para sa validation error
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    if (_selectedRole == 'Student' && !email.contains('@gbox')) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Gbox account (@gbox...) ang gamitin para sa Student login.'),
          // Kulay pula para sa maling email format ng Student
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    if (_selectedRole == 'Staff' && !email.endsWith('@gmail.com')) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Gmail account (@gmail.com) ang gamitin para sa Staff login.'),
          // Kulay pula para sa maling email format ng Staff
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      // Hanapin sa Supabase 'accounts' table ang tugmang role, email, at password
      final matchedAccount = await supabase
          .from('accounts')
          .select()
          .eq('role', _selectedRole)
          .eq('email', email)
          .eq('password', password)
          .maybeSingle();

      if (!mounted) return;
      setState(() => _isLoading = false);

      if (matchedAccount == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Maling email o password, o mag-Create Account muna.'),
            // Kulay pula kapag hindi nahanap ang account o mali ang password
            backgroundColor: Colors.red,
          ),
        );
        return;
      }

      if (_selectedRole == 'Staff') {
        // I-load ang detalye ng naka-login na Staff at ang pangalan ng kanyang tindahan
        final savedStore = (matchedAccount['store_name'] ?? '').toString().trim();
        currentStaffProfile['email'] = matchedAccount['email'] ?? email;
        currentStaffProfile['name'] = matchedAccount['name'] ?? 'Staff';
        currentStaffProfile['storeName'] =
            savedStore.isNotEmpty ? savedStore : (matchedAccount['name'] ?? 'My Store');

        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (context) => const StaffPage()),
        );
      } else {
        // I-load ang detalye ng naka-login na estudyante papunta sa Profile
        currentStudentProfile['email'] = matchedAccount['email'] ?? email;
        currentStudentProfile['name'] = matchedAccount['name'] ?? 'Student';
        currentStudentProfile['studentId'] = matchedAccount['student_id'] ?? '';
        currentStudentProfile['course'] = matchedAccount['course'] ?? '';
        currentStudentProfile['phone'] = matchedAccount['phone'] ?? '';
        currentStudentProfile['avatarUrl'] = matchedAccount['avatar_url'] ?? '';
        currentStudentProfile['imageBytes'] = null;

        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (context) => const MenuPage()),
        );
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Welcome ${matchedAccount['name']} ($_selectedRole)!'),
          // Kulay berde para sa matagumpay na login
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Hindi makakonekta sa Supabase: $e'),
          // Kulay pula kapag nag-error ang network o database
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // Kulay puting background ng login screen
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 28.0, vertical: 20.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // Logo container
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    // Light orange na background sa paligid ng logo
                    color: Colors.orange.shade50,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.fastfood_rounded,
                    size: 64,
                    // Kulay orange para sa logo icon
                    color: Colors.orange,
                  ),
                ),
                const SizedBox(height: 16),

                // Title
                const Text(
                  'CanteenGo',
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                    // Kulay orange para sa app title
                    color: Colors.orange,
                    letterSpacing: 1.1,
                  ),
                ),
                const SizedBox(height: 6),

                // Subtitle
                Text(
                  'Canteen Food Ordering',
                  style: TextStyle(
                    fontSize: 14,
                    // grey subtitle text
                    color: Colors.grey.shade600,
                  ),
                ),
                const SizedBox(height: 32),

                // Role selector
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    // Light grey na background para sa role switch container
                    color: Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      // Student option
                      Expanded(
                        child: GestureDetector(
                          onTap: () => setState(() => _selectedRole = 'Student'),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            decoration: BoxDecoration(
                              // Kulay orange kapag napili ang Student, transparent kapag hindi
                              color: _selectedRole == 'Student'
                                  ? Colors.orange
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            alignment: Alignment.center,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.school,
                                  size: 18,
                                  // Kulay puti kapag napili, abo kapag hindi
                                  color: _selectedRole == 'Student'
                                      ? Colors.white
                                      : Colors.grey.shade600,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  'Student',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    // Kulay puti kapag napili, abo kapag hindi
                                    color: _selectedRole == 'Student'
                                        ? Colors.white
                                        : Colors.grey.shade600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),

                      // Staff option
                      Expanded(
                        child: GestureDetector(
                          onTap: () => setState(() => _selectedRole = 'Staff'),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            decoration: BoxDecoration(
                              // Kulay orange kapag napili ang Staff, transparent kapag hindi
                              color: _selectedRole == 'Staff'
                                  ? Colors.orange
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            alignment: Alignment.center,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.storefront,
                                  size: 18,
                                  // Kulay puti kapag napili, abo kapag hindi
                                  color: _selectedRole == 'Staff'
                                      ? Colors.white
                                      : Colors.grey.shade600,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  'Staff',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    // Kulay puti kapag napili, abo kapag hindi
                                    color: _selectedRole == 'Staff'
                                        ? Colors.white
                                        : Colors.grey.shade600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                // Email field: Gbox para sa Student, Gmail para sa Staff
                TextField(
                  controller: _emailController,
                  keyboardType: TextInputType.emailAddress,
                  decoration: InputDecoration(
                    labelText: _selectedRole == 'Student'
                        ? 'Student Gbox Account'
                        : 'Staff Gmail Account',
                    hintText: _selectedRole == 'Student'
                        ? 'student@gbox.edu.ph'
                        : 'staff@gmail.com',
                    // Kulay orange para sa field icon
                    prefixIcon: const Icon(Icons.person_outline, color: Colors.orange),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      // Kulay orange na border kapag active
                      borderSide: const BorderSide(color: Colors.orange, width: 2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // Password field
                TextField(
                  controller: _passwordController,
                  obscureText: _isPasswordHidden,
                  decoration: InputDecoration(
                    labelText: 'Password',
                    // Kulay orange para sa field icon
                    prefixIcon: const Icon(Icons.lock_outline, color: Colors.orange),
                    suffixIcon: IconButton(
                      icon: Icon(
                        _isPasswordHidden
                            ? Icons.visibility_off_outlined
                            : Icons.visibility_outlined,
                        // Kulay abo para sa eye icon
                        color: Colors.grey,
                      ),
                      onPressed: () {
                        setState(() {
                          _isPasswordHidden = !_isPasswordHidden;
                        });
                      },
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      // Kulay orange na border kapag active
                      borderSide: const BorderSide(color: Colors.orange, width: 2),
                    ),
                  ),
                ),
                const SizedBox(height: 28),

                // Login button
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton(
                    onPressed: _isLoading ? null : _handleLogin,
                    style: ElevatedButton.styleFrom(
                      // Kulay orange na background ng Login button
                      backgroundColor: Colors.orange,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      elevation: 2,
                    ),
                    child: _isLoading
                        ? const SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(
                              // Kulay puti habang naglo-load
                              color: Colors.white,
                              strokeWidth: 2.5,
                            ),
                          )
                        : Text(
                            'Login as $_selectedRole',
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              // Kulay puti para sa text ng button
                              color: Colors.white,
                            ),
                          ),
                  ),
                ),
                const SizedBox(height: 16),

                // Create Account button papunta sa RegisterPage
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      'Wala pang account? ',
                      style: TextStyle(
                        // Kulay abo para sa regular text
                        color: Colors.grey.shade700,
                      ),
                    ),
                    TextButton(
                      onPressed: () async {
                        final result = await Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => RegisterPage(
                              initialRole: _selectedRole,
                            ),
                          ),
                        );

                        if (result is Map<String, dynamic>) {
                          setState(() {
                            _selectedRole = result['role'] ?? _selectedRole;
                            _emailController.text = result['email'] ?? '';
                            _passwordController.clear();
                          });
                        }
                      },
                      child: const Text(
                        'Create Account',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          // Kulay orange para sa Create Account link
                          color: Colors.orange,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
