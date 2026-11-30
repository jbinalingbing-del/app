import 'package:flutter/material.dart';
import 'menu_page.dart';
import 'staff_page.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  // Text controllers para sa inputs
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  // Role: 'Student' o 'Staff'
  String _selectedRole = 'Student';

  // Toggle para itago o ipakita ang password
  bool _isPasswordHidden = true;

  // Loading state
  bool _isLoading = false;

  // Login handler
  void _handleLogin() async {
    final email = _emailController.text.trim();
    final password = _passwordController.text.trim();

    if (email.isEmpty || password.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Pakilagay ang iyong Email/ID at Password'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() => _isLoading = true);

    await Future.delayed(const Duration(milliseconds: 600));

    if (!mounted) return;
    setState(() => _isLoading = false);

    if (_selectedRole == 'Staff') {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (context) => const StaffPage()),
      );
    } else {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (context) => const MenuPage()),
      );
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Maligayang pagdating bilang $_selectedRole!'),
        backgroundColor: Colors.green,
      ),
    );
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
                  'Order fresh food anytime, anywhere!',
                  style: TextStyle(
                    fontSize: 14,
                    // Kulay abo para sa subtitle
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

                // Email / Student ID field
                TextField(
                  controller: _emailController,
                  keyboardType: TextInputType.emailAddress,
                  decoration: InputDecoration(
                    labelText: _selectedRole == 'Student'
                        ? 'Student ID / Email'
                        : 'Staff Email',
                    hintText: _selectedRole == 'Student'
                        ? 'student@canteen.com'
                        : 'staff@canteen.com',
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

                // Guest / quick access button
                TextButton(
                  onPressed: () {
                    Navigator.pushReplacement(
                      context,
                      MaterialPageRoute(builder: (context) => const MenuPage()),
                    );
                  },
                  child: Text(
                    'Pumasok bilang Guest (Tingnan lang ang Menu)',
                    style: TextStyle(
                      // Kulay orange para sa guest text button
                      color: Colors.orange.shade800,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
