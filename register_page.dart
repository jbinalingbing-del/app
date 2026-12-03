import 'package:flutter/material.dart';
import 'supabase_service.dart';

class RegisterPage extends StatefulWidget {
  // Optional initial role galing sa Login page (Student o Staff)
  final String initialRole;

  const RegisterPage({super.key, this.initialRole = 'Student'});

  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _storeNameController = TextEditingController();
  final TextEditingController _studentIdController = TextEditingController();
  final TextEditingController _courseController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _confirmPasswordController = TextEditingController();

  late String _selectedRole;
  bool _isPasswordHidden = true;
  bool _isConfirmPasswordHidden = true;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _selectedRole = widget.initialRole;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _storeNameController.dispose();
    _studentIdController.dispose();
    _courseController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  // Helper para magpakita ng error message gamit ang pulang SnackBar
  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        // Kulay pula na background para sa error alert
        backgroundColor: Colors.red,
      ),
    );
  }

  // Validation ng email base sa role: Gbox para sa Student, Gmail para sa Staff
  bool _isValidRoleEmail(String email) {
    final lower = email.toLowerCase();
    if (_selectedRole == 'Student') {
      final atIndex = lower.indexOf('@gbox');
      if (atIndex <= 0) return false;
      final domainPart = lower.substring(atIndex);
      return domainPart.contains('.');
    } else {
      final atIndex = lower.indexOf('@gmail.com');
      return atIndex > 0 && lower.endsWith('@gmail.com');
    }
  }

  // Mag-save ng bagong account papunta sa Supabase 'accounts' table
  Future<void> _handleRegister() async {
    final name = _nameController.text.trim();
    final storeName = _storeNameController.text.trim();
    final studentId = _studentIdController.text.trim();
    final course = _courseController.text.trim();
    final phone = _phoneController.text.trim();
    final email = _emailController.text.trim().toLowerCase();
    final password = _passwordController.text;
    final confirmPassword = _confirmPasswordController.text;

    if (name.isEmpty || email.isEmpty || password.isEmpty || confirmPassword.isEmpty) {
      _showError('Pakipunan ang lahat ng kailangang detalye.');
      return;
    }

    if (_selectedRole == 'Staff' && storeName.isEmpty) {
      _showError('Pakilagay ang pangalan ng iyong Tindahan / Stall.');
      return;
    }

    if (_selectedRole == 'Student' && (studentId.isEmpty || course.isEmpty)) {
      _showError('Pakilagay ang iyong Student ID at Course/Section.');
      return;
    }

    if (!_isValidRoleEmail(email)) {
      _showError(
        _selectedRole == 'Student'
            ? 'Gbox account (hal. name@gbox.edu.ph) ang gamitin para sa Student.'
            : 'Gmail account (hal. name@gmail.com) ang gamitin para sa Staff.',
      );
      return;
    }

    if (password.length < 6) {
      _showError('Ang password ay dapat may hindi bababa sa 6 na characters.');
      return;
    }

    if (password != confirmPassword) {
      _showError('Hindi tugma ang Password at Confirm Password.');
      return;
    }

    setState(() => _isLoading = true);

    try {
      // I-check sa Supabase kung naka-register na ang email
      final existing = await supabase
          .from('accounts')
          .select('id')
          .eq('email', email)
          .maybeSingle();

      if (existing != null) {
        if (!mounted) return;
        setState(() => _isLoading = false);
        _showError('Mayroon nang account gamit ang email na ito.');
        return;
      }

      // I-insert ang bagong account sa Supabase 'accounts' table
      await supabase.from('accounts').insert({
        'role': _selectedRole,
        'name': name,
        'store_name': _selectedRole == 'Staff' ? storeName : '',
        'student_id': _selectedRole == 'Student' ? studentId : '',
        'course': _selectedRole == 'Student' ? course : '',
        'phone': _selectedRole == 'Student' ? phone : '',
        'email': email,
        'password': password,
        'avatar_url': '',
      });

      if (!mounted) return;
      setState(() => _isLoading = false);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Account created! Pwede ka nang mag-login bilang $_selectedRole.'),
          // Kulay berde na background para sa matagumpay na registration
          backgroundColor: Colors.green,
        ),
      );

      Navigator.pop(context, {
        'email': email,
        'role': _selectedRole,
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      _showError('Hindi makapag-register sa Supabase: $e');
    }
  }

  InputDecoration _buildInputDecoration({
    required String label,
    String? hint,
    required IconData icon,
    Widget? suffixIcon,
  }) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      // Kulay orange para sa icon sa kaliwa ng input field
      prefixIcon: Icon(icon, color: Colors.orange),
      suffixIcon: suffixIcon,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        // Kulay orange na border kapag pinipindot o nagta-type sa field
        borderSide: const BorderSide(color: Colors.orange, width: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // Kulay puting background ng registration screen
      backgroundColor: Colors.white,
      appBar: AppBar(
        // Kulay orange na background ng header bar
        backgroundColor: Colors.orange,
        // Kulay puting kulay ng title at back icon
        foregroundColor: Colors.white,
        title: const Text('Create Account'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 20.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Gumawa ng Account',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  // Kulay orange para sa main heading
                  color: Colors.orange,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                _selectedRole == 'Student'
                    ? 'Gamitin ang iyong Gbox account para makapag-register.'
                    : 'Gamitin ang iyong Gmail account para sa Staff registration.',
                style: TextStyle(
                  fontSize: 13,
                  // Kulay abo para sa subtitle description
                  color: Colors.grey.shade600,
                ),
              ),
              const SizedBox(height: 20),

              // Role selector (Student vs Staff)
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  // Light grey na background para sa role switch container
                  color: Colors.grey.shade100,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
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
                                'Student (Gbox)',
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
                                'Staff (Gmail)',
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
              const SizedBox(height: 20),

              TextField(
                controller: _nameController,
                decoration: _buildInputDecoration(
                  label: 'Full Name',
                  hint: _selectedRole == 'Student'
                      ? 'e.g. Juan Dela Cruz'
                      : 'e.g. Maria Santos',
                  icon: Icons.person_outline,
                ),
              ),
              const SizedBox(height: 14),

              if (_selectedRole == 'Staff') ...[
                // Pangalan ng tindahan o stall para sa sarili nilang menu
                TextField(
                  controller: _storeNameController,
                  decoration: _buildInputDecoration(
                    label: 'Store / Tindahan Name',
                    hint: 'e.g. Ate Maria Eatery',
                    icon: Icons.storefront_outlined,
                  ),
                ),
                const SizedBox(height: 14),
              ],

              if (_selectedRole == 'Student') ...[
                TextField(
                  controller: _studentIdController,
                  decoration: _buildInputDecoration(
                    label: 'Student ID Number',
                    hint: 'e.g. 2024-00123',
                    icon: Icons.badge_outlined,
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _courseController,
                  decoration: _buildInputDecoration(
                    label: 'Course / Year & Section',
                    hint: 'e.g. ACT - 2A',
                    icon: Icons.class_outlined,
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _phoneController,
                  keyboardType: TextInputType.phone,
                  decoration: _buildInputDecoration(
                    label: 'Contact Number (Optional)',
                    hint: 'e.g. 09123456789',
                    icon: Icons.phone_outlined,
                  ),
                ),
                const SizedBox(height: 14),
              ],

              TextField(
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                decoration: _buildInputDecoration(
                  label: _selectedRole == 'Student'
                      ? 'Gbox Account'
                      : 'Gmail Account',
                  hint: _selectedRole == 'Student'
                      ? 'name@gbox.edu.ph'
                      : 'name@gmail.com',
                  icon: Icons.email_outlined,
                ),
              ),
              const SizedBox(height: 14),

              TextField(
                controller: _passwordController,
                obscureText: _isPasswordHidden,
                decoration: _buildInputDecoration(
                  label: 'Password',
                  hint: 'Minimum 6 characters',
                  icon: Icons.lock_outline,
                  suffixIcon: IconButton(
                    icon: Icon(
                      _isPasswordHidden
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined,
                      // Kulay abo para sa eye toggle icon
                      color: Colors.grey,
                    ),
                    onPressed: () {
                      setState(() {
                        _isPasswordHidden = !_isPasswordHidden;
                      });
                    },
                  ),
                ),
              ),
              const SizedBox(height: 14),

              TextField(
                controller: _confirmPasswordController,
                obscureText: _isConfirmPasswordHidden,
                decoration: _buildInputDecoration(
                  label: 'Confirm Password',
                  icon: Icons.lock_reset_outlined,
                  suffixIcon: IconButton(
                    icon: Icon(
                      _isConfirmPasswordHidden
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined,
                      // Kulay abo para sa eye toggle icon
                      color: Colors.grey,
                    ),
                    onPressed: () {
                      setState(() {
                        _isConfirmPasswordHidden = !_isConfirmPasswordHidden;
                      });
                    },
                  ),
                ),
              ),
              const SizedBox(height: 24),

              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  onPressed: _isLoading ? null : _handleRegister,
                  style: ElevatedButton.styleFrom(
                    // Kulay orange na background ng Create Account button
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
                          'Create $_selectedRole Account',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            // Kulay puti para sa text ng button
                            color: Colors.white,
                          ),
                        ),
                ),
              ),
              const SizedBox(height: 12),

              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    'Mayroon ka nang account? ',
                    style: TextStyle(
                      // Kulay abo para sa regular text
                      color: Colors.grey.shade700,
                    ),
                  ),
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text(
                      'Mag-login dito',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        // Kulay orange para sa clickable login link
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
    );
  }
}
