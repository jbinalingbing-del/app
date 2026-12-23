import 'package:flutter/material.dart';
import '../services/supabase_service.dart';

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
  String? _nameError;
  String? _storeNameError;
  String? _studentIdError;
  String? _courseError;
  String? _emailError;
  String? _passwordError;
  String? _confirmPasswordError;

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

    String? nameErr;
    String? storeErr;
    String? studentIdErr;
    String? courseErr;
    String? emailErr;
    String? passwordErr;
    String? confirmErr;

    if (name.isEmpty) {
      nameErr = 'Please enter your full name.';
    }

    if (_selectedRole == 'Staff' && storeName.isEmpty) {
      storeErr = 'Please enter your Store / Stall name.';
    }

    if (_selectedRole == 'Student') {
      if (studentId.isEmpty) {
        studentIdErr = 'Please enter your Student ID.';
      }
      if (course.isEmpty) {
        courseErr = 'Please enter your Course/Section.';
      }
    }

    if (email.isEmpty) {
      emailErr = 'Please enter your email.';
    } else if (!_isValidRoleEmail(email)) {
      emailErr = _selectedRole == 'Student'
          ? 'Use a Gbox account (e.g. name@gbox.edu.ph).'
          : 'Use a Gmail account (e.g. name@gmail.com).';
    }

    if (password.isEmpty) {
      passwordErr = 'Please enter a password.';
    } else if (password.length < 6) {
      passwordErr = 'Password must be at least 6 characters long.';
    }

    if (confirmPassword.isEmpty) {
      confirmErr = 'Please confirm your password.';
    } else if (password != confirmPassword) {
      confirmErr = 'Password and Confirm Password do not match.';
    }

    if (nameErr != null ||
        storeErr != null ||
        studentIdErr != null ||
        courseErr != null ||
        emailErr != null ||
        passwordErr != null ||
        confirmErr != null) {
      setState(() {
        _nameError = nameErr;
        _storeNameError = storeErr;
        _studentIdError = studentIdErr;
        _courseError = courseErr;
        _emailError = emailErr;
        _passwordError = passwordErr;
        _confirmPasswordError = confirmErr;
      });
      _showError('Please check the highlighted fields in red.');
      return;
    }

    setState(() {
      _nameError = null;
      _storeNameError = null;
      _studentIdError = null;
      _courseError = null;
      _emailError = null;
      _passwordError = null;
      _confirmPasswordError = null;
      _isLoading = true;
    });

    await ensureAppInitialized();

    final accountData = {
      'role': _selectedRole,
      'name': name,
      'store_name': _selectedRole == 'Staff' ? storeName : '',
      'student_id': _selectedRole == 'Student' ? studentId : '',
      'course': _selectedRole == 'Student' ? course : '',
      'phone': _selectedRole == 'Student' ? phone : '',
      'email': email,
      'password': password,
      'avatar_url': '',
    };

    try {
      // I-check sa Supabase kung naka-register na ang email
      final existing = await supabase
          .from('accounts')
          .select('id')
          .eq('email', email)
          .maybeSingle()
          .timeout(const Duration(seconds: 4));

      if (existing != null) {
        if (!mounted) return;
        setState(() {
          _isLoading = false;
          _emailError = 'An account with this email already exists.';
        });
        _showError('An account with this email already exists.');
        return;
      }

      // I-insert ang bagong account sa Supabase 'accounts' table at i-save din sa local
      await supabase
          .from('accounts')
          .insert(accountData)
          .timeout(const Duration(seconds: 4));
      await saveLocalAccount(accountData, pendingSync: false);

      if (!mounted) return;
      setState(() => _isLoading = false);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Account created! You can now log in as $_selectedRole.'),
          // Kulay berde na background para sa matagumpay na registration
          backgroundColor: Colors.green,
        ),
      );

      Navigator.pop(context, {
        'email': email,
        'role': _selectedRole,
      });
    } catch (_) {
      // Kung walang WiFi / offline, i-check sa local accounts at i-save sa pending sync
      final localAccounts = await getLocalAccounts();
      final existsLocally = localAccounts.any(
        (a) => (a['email'] ?? '').toString().toLowerCase() == email,
      );

      if (existsLocally) {
        if (!mounted) return;
        setState(() {
          _isLoading = false;
          _emailError = 'An account with this email already exists.';
        });
        _showError('An account with this email already exists.');
        return;
      }

      await saveLocalAccount(accountData, pendingSync: true);

      if (!mounted) return;
      setState(() => _isLoading = false);

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Saved on phone (Offline)! This will auto-sync once WiFi is back.'),
          // Kulay brown na background para sa offline save notice
          backgroundColor: Color.fromARGB(255, 192, 145, 128),
        ),
      );

      Navigator.pop(context, {
        'email': email,
        'role': _selectedRole,
      });
    }
  }

  InputDecoration _buildInputDecoration({
    required String label,
    String? hint,
    String? errorText,
    required IconData icon,
    Widget? suffixIcon,
  }) {
    return InputDecoration(
      filled: true,
      // Puting pill input katulad ng reference design
      fillColor: Colors.white,
      floatingLabelBehavior: FloatingLabelBehavior.never,
      hintText: hint != null ? '$label ($hint)' : label,
      hintStyle: TextStyle(color: Colors.grey.shade500, fontSize: 13),
      errorText: errorText,
      // Kulay pula para sa error message sa ilalim ng field
      errorStyle: const TextStyle(color: Colors.redAccent),
      // Warm caramel brown para sa icon sa kaliwa ng input field
      prefixIcon: Icon(icon, color: const Color(0xFF9E7356)),
      suffixIcon: suffixIcon,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(28),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(28),
        // Warm caramel brown na border kapag pinipindot o nagta-type sa field
        borderSide: const BorderSide(color: Color(0xFF9E7356), width: 2),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(28),
        // Kulay pulang border kapag may kulang o maling input
        borderSide: const BorderSide(color: Colors.redAccent, width: 1.5),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(28),
        // Kulay pulang border kapag active at may error
        borderSide: const BorderSide(color: Colors.redAccent, width: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // Dark charcoal-navy background katulad ng reference theme
      backgroundColor: const Color(0xFF1D202A),
      appBar: AppBar(
        // Dark navy header bar
        backgroundColor: const Color(0xFF181B24),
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
                'Create Account',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  // Warm caramel brown para sa main heading
                  color: Color(0xFF9E7356),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                _selectedRole == 'Student'
                    ? 'Use your Gbox account to register.'
                    : 'Use your Gmail account for Staff registration.',
                style: const TextStyle(
                  fontSize: 13,
                  // Soft grey-taupe para sa subtitle description
                  color: Color(0xFFA0A4B0),
                ),
              ),
              const SizedBox(height: 20),

              // Role selector (Student vs Staff)
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  // Dark slate na background para sa role switch container
                  color: const Color(0xFF272B38),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: GestureDetector(
                        onTap: () => setState(() => _selectedRole = 'Student'),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          decoration: BoxDecoration(
                            // Warm caramel brown kapag napili ang Student, transparent kapag hindi
                            color: _selectedRole == 'Student'
                                ? const Color(0xFF9E7356)
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          alignment: Alignment.center,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.person_outline,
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
                            // Warm caramel brown kapag napili ang Staff, transparent kapag hindi
                            color: _selectedRole == 'Staff'
                                ? const Color(0xFF9E7356)
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(10),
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
                style: const TextStyle(color: Color(0xFF1D202A)),
                controller: _nameController,
                onChanged: (_) {
                  if (_nameError != null) setState(() => _nameError = null);
                },
                decoration: _buildInputDecoration(
                  label: 'Full Name',
                  hint: _selectedRole == 'Student'
                      ? 'e.g. Juan Dela Cruz'
                      : 'e.g. Maria Santos',
                  errorText: _nameError,
                  icon: Icons.person_outline,
                ),
              ),
              const SizedBox(height: 14),

              if (_selectedRole == 'Staff') ...[
                // Pangalan ng tindahan o stall para sa sarili nilang menu
                TextField(
                  style: const TextStyle(color: Color(0xFF1D202A)),
                  controller: _storeNameController,
                  onChanged: (_) {
                    if (_storeNameError != null) {
                      setState(() => _storeNameError = null);
                    }
                  },
                  decoration: _buildInputDecoration(
                    label: 'Store / Stall Name',
                    hint: 'e.g. Ate Maria Eatery',
                    errorText: _storeNameError,
                    icon: Icons.storefront_outlined,
                  ),
                ),
                const SizedBox(height: 14),
              ],

              if (_selectedRole == 'Student') ...[
                TextField(
                  style: const TextStyle(color: Color(0xFF1D202A)),
                  controller: _studentIdController,
                  onChanged: (_) {
                    if (_studentIdError != null) {
                      setState(() => _studentIdError = null);
                    }
                  },
                  decoration: _buildInputDecoration(
                    label: 'Student ID Number',
                    hint: 'e.g. 2024-00123',
                    errorText: _studentIdError,
                    icon: Icons.badge_outlined,
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  style: const TextStyle(color: Color(0xFF1D202A)),
                  controller: _courseController,
                  onChanged: (_) {
                    if (_courseError != null) setState(() => _courseError = null);
                  },
                  decoration: _buildInputDecoration(
                    label: 'Course / Year & Section',
                    hint: 'e.g. ACT - 2A',
                    errorText: _courseError,
                    icon: Icons.class_outlined,
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  style: const TextStyle(color: Color(0xFF1D202A)),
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
                style: const TextStyle(color: Color(0xFF1D202A)),
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                onChanged: (_) {
                  if (_emailError != null) setState(() => _emailError = null);
                },
                decoration: _buildInputDecoration(
                  label: _selectedRole == 'Student'
                      ? 'Gbox Account'
                      : 'Gmail Account',
                  hint: _selectedRole == 'Student'
                      ? 'name@gbox.edu.ph'
                      : 'name@gmail.com',
                  errorText: _emailError,
                  icon: Icons.email_outlined,
                ),
              ),
              const SizedBox(height: 14),

              TextField(
                style: const TextStyle(color: Color(0xFF1D202A)),
                controller: _passwordController,
                obscureText: _isPasswordHidden,
                onChanged: (value) {
                  setState(() {
                    _passwordError = null;
                    if (value.isEmpty) _isPasswordHidden = true;
                  });
                },
                decoration: _buildInputDecoration(
                  label: 'Password',
                  hint: 'Minimum 6 characters',
                  errorText: _passwordError,
                  icon: Icons.lock_outline,
                  suffixIcon: _passwordController.text.isNotEmpty
                      ? IconButton(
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
                        )
                      : null,
                ),
              ),
              const SizedBox(height: 14),

              TextField(
                style: const TextStyle(color: Color(0xFF1D202A)),
                controller: _confirmPasswordController,
                obscureText: _isConfirmPasswordHidden,
                onChanged: (value) {
                  setState(() {
                    _confirmPasswordError = null;
                    if (value.isEmpty) _isConfirmPasswordHidden = true;
                  });
                },
                decoration: _buildInputDecoration(
                  label: 'Confirm Password',
                  errorText: _confirmPasswordError,
                  icon: Icons.lock_reset_outlined,
                  suffixIcon: _confirmPasswordController.text.isNotEmpty
                      ? IconButton(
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
                        )
                      : null,
                ),
              ),
              const SizedBox(height: 24),

              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  onPressed: _isLoading ? null : _handleRegister,
                  style: ElevatedButton.styleFrom(
                    // Warm caramel brown na background ng Create Account button
                    backgroundColor: const Color(0xFF9E7356),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(28),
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
                  const Text(
                    'Already have an account? ',
                    style: TextStyle(
                      // Soft grey para sa regular text
                      color: Color(0xFFA0A4B0),
                    ),
                  ),
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text(
                      'Login here',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        // Warm caramel brown para sa clickable login link
                        color: Color(0xFF9E7356),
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
