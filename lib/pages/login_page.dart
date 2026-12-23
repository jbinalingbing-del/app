import 'package:flutter/material.dart';
import 'menu_page.dart';
import 'profile_page.dart';
import 'register_page.dart';
import 'staff_page.dart';
import '../services/supabase_service.dart';

// Palitan ito ng image link (https://...)  (canteen/...) para mapalitan ang logo
const String _loginLogoSource = 'canteen/canteengo_logo.png';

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
  String? _emailError;
  String? _passwordError;

  @override
  void initState() {
    super.initState();
  }

  // Login handler gamit ang Supabase 'accounts' table
  Future<void> _handleLogin() async {
    final email = _emailController.text.trim().toLowerCase();
    final password = _passwordController.text;

    String? emailErr;
    String? passwordErr;

    if (email.isEmpty) {
      emailErr = 'Please enter your email.';
    } else if (_selectedRole == 'Student' && !email.contains('@gbox')) {
      emailErr = 'Please use a Gbox account (@gbox...) for Student login.';
    } else if (_selectedRole == 'Staff' && !email.endsWith('@gmail.com')) {
      emailErr = 'Please use a Gmail account (@gmail.com) for Staff login.';
    }

    if (password.isEmpty) {
      passwordErr = 'Please enter your password.';
    }

    if (emailErr != null || passwordErr != null) {
      setState(() {
        _emailError = emailErr;
        _passwordError = passwordErr;
      });
      return;
    }

    setState(() {
      _emailError = null;
      _passwordError = null;
      _isLoading = true;
    });

    await ensureAppInitialized();

    // 1. I-check muna agad sa local SQLite cache (may 3 seconds loading para smooth ang transition)
    final results = await Future.wait([
      getLocalAccounts(),
      Future.delayed(const Duration(seconds: 3)),
    ]);
    final localAccounts = results[0] as List<Map<String, dynamic>>;
    Map<String, dynamic>? matchedAccount =
        localAccounts.cast<Map<String, dynamic>?>().firstWhere(
              (acc) =>
                  acc != null &&
                  acc['role'] == _selectedRole &&
                  (acc['email'] ?? '').toString().toLowerCase() == email &&
                  acc['password'] == password,
              orElse: () => null,
            );

    bool isOfflineLogin = false;

    if (matchedAccount != null) {
      // Nahanap sa local SQLite: pumasok agad nang walang hintay, i-sync sa background kung may WiFi
      syncPendingData();
    } else {
      // 2. Kung wala pa sa local SQLite (hal. bagong phone), hanapin sa Supabase
      try {
        matchedAccount = await supabase
            .from('accounts')
            .select()
            .eq('role', _selectedRole)
            .eq('email', email)
            .eq('password', password)
            .maybeSingle()
            .timeout(const Duration(seconds: 4));

        if (matchedAccount != null) {
          await saveLocalAccount(matchedAccount, pendingSync: false);
          syncPendingData();
        }
      } catch (_) {
        isOfflineLogin = true;
      }
    }

    if (!mounted) return;
    setState(() => _isLoading = false);

    if (matchedAccount == null) {
      setState(() {
        _passwordError = isOfflineLogin
            ? 'Account not found in offline cache.'
            : 'Incorrect email or password.';
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isOfflineLogin
                ? 'No internet connection and account was not found in offline cache.'
                : 'Incorrect email or password, or please create an account first.',
          ),
          // Kulay pula kapag hindi nahanap ang account o mali ang password
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    if (_selectedRole == 'Staff') {
      // I-load ang detalye ng naka-login na Staff at ang pangalan ng kanyang tindahan
      final savedStore = (matchedAccount['store_name'] ?? '').toString().trim();
      currentStaffProfile['email'] =
          (matchedAccount['email'] ?? email).toString().trim().toLowerCase();
      currentStaffProfile['name'] = matchedAccount['name'] ?? 'Staff';
      currentStaffProfile['storeName'] =
          savedStore.isNotEmpty ? savedStore : (matchedAccount['name'] ?? 'My Store');
      currentStaffProfile['avatarUrl'] = matchedAccount['avatar_url'] ?? '';
      currentStaffProfile['imageBytes'] = null;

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
        content: Text(
          isOfflineLogin
              ? 'Welcome ${matchedAccount['name']} (Offline Mode)'
              : 'Welcome ${matchedAccount['name']} ($_selectedRole)!',
        ),
        // Kulay berde para sa matagumpay na login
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

  // Forgot Password Dialog
  void _showForgotPasswordDialog() {
    final emailController = TextEditingController(text: _emailController.text);
    final newPasswordController = TextEditingController();
    final confirmPasswordController = TextEditingController();
    bool isResetting = false;
    bool obscureNew = true;
    bool obscureConfirm = true;

    showDialog(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: const Text('Reset Password'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Enter your email and new password to reset your account password.',
                  style: TextStyle(fontSize: 13, color: Colors.grey),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: emailController,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    labelText: 'Email Address',
                    prefixIcon: Icon(Icons.email_outlined, color: Color(0xFF9E7356)),
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: newPasswordController,
                  obscureText: obscureNew,
                  decoration: InputDecoration(
                    labelText: 'New Password',
                    prefixIcon: const Icon(Icons.lock_outline, color: Color(0xFF9E7356)),
                    suffixIcon: IconButton(
                      icon: Icon(obscureNew ? Icons.visibility_off : Icons.visibility),
                      onPressed: () => setDialogState(() => obscureNew = !obscureNew),
                    ),
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: confirmPasswordController,
                  obscureText: obscureConfirm,
                  decoration: InputDecoration(
                    labelText: 'Confirm New Password',
                    prefixIcon: const Icon(Icons.lock_outline, color: Color(0xFF9E7356)),
                    suffixIcon: IconButton(
                      icon: Icon(obscureConfirm ? Icons.visibility_off : Icons.visibility),
                      onPressed: () => setDialogState(() => obscureConfirm = !obscureConfirm),
                    ),
                    border: const OutlineInputBorder(),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: isResetting ? null : () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF9E7356)),
              onPressed: isResetting
                  ? null
                  : () async {
                      final email = emailController.text.trim().toLowerCase();
                      final newPass = newPasswordController.text;
                      final confirmPass = confirmPasswordController.text;

                      if (email.isEmpty) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Please enter your email address.'), backgroundColor: Colors.red),
                        );
                        return;
                      }
                      if (newPass.isEmpty || newPass.length < 6) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Password must be at least 6 characters.'), backgroundColor: Colors.red),
                        );
                        return;
                      }
                      if (newPass != confirmPass) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Passwords do not match.'), backgroundColor: Colors.red),
                        );
                        return;
                      }

                      setDialogState(() => isResetting = true);

                      try {
                        await ensureAppInitialized();
                        final localAccounts = await getLocalAccounts();
                        var matchedAcc = localAccounts.cast<Map<String, dynamic>?>().firstWhere(
                              (acc) => acc != null && (acc['email'] ?? '').toString().toLowerCase() == email,
                              orElse: () => null,
                            );

                        if (matchedAcc == null) {
                          try {
                            final remoteAcc = await supabase
                                .from('accounts')
                                .select()
                                .eq('email', email)
                                .maybeSingle()
                                .timeout(const Duration(seconds: 3));
                            if (remoteAcc != null) {
                              matchedAcc = remoteAcc;
                            }
                          } catch (_) {}
                        }

                        if (matchedAcc == null) {
                          // Fallback: create or allow local login entry if account not pre-cached
                          final isStudent = email.contains('@gbox');
                          matchedAcc = {
                            'email': email,
                            'role': isStudent ? 'Student' : 'Staff',
                            'name': isStudent ? 'Student' : 'Staff',
                            'store_name': isStudent ? '' : 'My Store',
                            'student_id': isStudent ? '2024-00000' : '',
                            'course': isStudent ? 'ACT - 2A' : '',
                            'phone': '',
                            'password': newPass,
                            'avatar_url': '',
                          };
                        } else {
                          matchedAcc['password'] = newPass;
                        }

                        await saveLocalAccount(matchedAcc, pendingSync: true);

                        try {
                          await supabase
                              .from('accounts')
                              .update({'password': newPass})
                              .eq('email', email)
                              .timeout(const Duration(seconds: 3));
                        } catch (_) {}

                        if (!dialogContext.mounted) return;
                        Navigator.pop(dialogContext);
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Password successfully reset! You can now log in with your new password.'),
                            backgroundColor: Colors.green,
                          ),
                        );
                      } catch (e) {
                        setDialogState(() => isResetting = false);
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('Error resetting password: $e'), backgroundColor: Colors.red),
                        );
                      }
                    },
              child: isResetting
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                  : const Text('Reset Password', style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // Dark charcoal-navy background katulad ng reference theme
      backgroundColor: const Color(0xFF1D202A),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 28.0, vertical: 20.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // Logo container (pwedeng palitan ang picture gamit ang _loginLogoSource)
                Container(
                  width: 104,
                  height: 104,
                  decoration: const BoxDecoration(
                    // Dark slate na bilog sa paligid ng logo
                    color: Color(0xFF272B38),
                    shape: BoxShape.circle,
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: _loginLogoSource.startsWith('http')
                      ? Image.network(
                          _loginLogoSource,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => const Icon(
                            Icons.fastfood_rounded,
                            size: 64,
                            // Warm caramel brown para sa fallback logo icon
                            color: Color(0xFF9E7356),
                          ),
                        )
                      : _loginLogoSource.isNotEmpty
                          ? Image.asset(
                              _loginLogoSource,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) => const Icon(
                                Icons.fastfood_rounded,
                                size: 64,
                                // Warm caramel brown para sa fallback logo icon
                                color: Color(0xFF9E7356),
                              ),
                            )
                          : const Icon(
                              Icons.fastfood_rounded,
                              size: 64,
                              // Warm caramel brown para sa logo icon
                              color: Color(0xFF9E7356),
                            ),
                ),
                const SizedBox(height: 16),

                // Title
                const Text(
                  'CanteenGo',
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                    // Warm caramel brown para sa app title
                    color: Color(0xFF9E7356),
                    letterSpacing: 1.1,
                  ),
                ),
                const SizedBox(height: 6),

                // Subtitle
                const Text(
                  'Canteen Food Ordering',
                  style: TextStyle(
                    fontSize: 14,
                    // Soft grey-taupe subtitle text sa dark background
                    color: Color(0xFFA0A4B0),
                  ),
                ),
                const SizedBox(height: 32),

                // Role selector
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    // Dark slate na background para sa role switch container
                    color: const Color(0xFF272B38),
                    borderRadius: BorderRadius.circular(14),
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
                  style: const TextStyle(color: Color(0xFF1D202A)),
                  onChanged: (_) {
                    if (_emailError != null) {
                      setState(() => _emailError = null);
                    }
                  },
                  decoration: InputDecoration(
                    filled: true,
                    // Puting pill input katulad ng reference design
                    fillColor: Colors.white,
                    floatingLabelBehavior: FloatingLabelBehavior.never,
                    hintText: _selectedRole == 'Student'
                        ? 'Student Gbox Account (e.g. student@gbox.edu.ph)'
                        : 'Staff Gmail Account (e.g. staff@gmail.com)',
                    hintStyle: TextStyle(color: Colors.grey.shade500, fontSize: 13),
                    errorText: _emailError,
                    // Kulay pula para sa error text at error border
                    errorStyle: const TextStyle(color: Colors.redAccent),
                    // Warm caramel brown para sa field icon
                    prefixIcon: const Icon(Icons.person_outline, color: Color(0xFF9E7356)),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(28),
                      borderSide: BorderSide.none,
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(28),
                      // Warm caramel brown na border kapag active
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
                  ),
                ),
                const SizedBox(height: 16),

                // Password field
                TextField(
                  controller: _passwordController,
                  obscureText: _isPasswordHidden,
                  style: const TextStyle(color: Color(0xFF1D202A)),
                  onChanged: (value) {
                    setState(() {
                      _passwordError = null;
                      if (value.isEmpty) {
                        _isPasswordHidden = true;
                      }
                    });
                  },
                  decoration: InputDecoration(
                    filled: true,
                    // Puting pill input katulad ng reference design
                    fillColor: Colors.white,
                    floatingLabelBehavior: FloatingLabelBehavior.never,
                    hintText: 'Password',
                    hintStyle: TextStyle(color: Colors.grey.shade500, fontSize: 14),
                    errorText: _passwordError,
                    // Kulay pula para sa error text
                    errorStyle: const TextStyle(color: Colors.redAccent),
                    // Warm caramel brown para sa field icon
                    prefixIcon: const Icon(Icons.lock_outline, color: Color(0xFF9E7356)),
                    // Ipakita lang ang eye icon kapag may nakatype na sa password
                    suffixIcon: _passwordController.text.isNotEmpty
                        ? IconButton(
                            icon: Icon(
                              _isPasswordHidden
                                  ? Icons.visibility_off_outlined
                                  : Icons.visibility_outlined,
                              // Kulay abo para sa eye icon
                              color: Colors.grey.shade600,
                            ),
                            onPressed: () {
                              setState(() {
                                _isPasswordHidden = !_isPasswordHidden;
                              });
                            },
                          )
                        : null,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(28),
                      borderSide: BorderSide.none,
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(28),
                      // Warm caramel brown na border kapag active
                      borderSide: const BorderSide(color: Color(0xFF9E7356), width: 2),
                    ),
                    errorBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(28),
                      // Kulay pulang border kapag may kulang o maling password
                      borderSide: const BorderSide(color: Colors.redAccent, width: 1.5),
                    ),
                    focusedErrorBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(28),
                      // Kulay pulang border kapag active at may error
                      borderSide: const BorderSide(color: Colors.redAccent, width: 2),
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                // Forgot Password button
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: _showForgotPasswordDialog,
                    child: const Text(
                      'Forgot Password?',
                      style: TextStyle(
                        color: Color(0xFF9E7356),
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 20),

                // Login button
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton(
                    onPressed: _isLoading ? null : _handleLogin,
                    style: ElevatedButton.styleFrom(
                      // Warm caramel brown na background ng Login button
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
                    const Text(
                      "Don't have an account? ",
                      style: TextStyle(
                        // Soft grey para sa regular text sa dark background
                        color: Color(0xFFA0A4B0),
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
                          // Warm caramel brown para sa Create Account link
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
      ),
    );
  }
}
