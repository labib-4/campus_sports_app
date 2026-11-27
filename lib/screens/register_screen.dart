import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../services/auth_service.dart';
import '../theme/app_theme.dart';
import 'email_verification_screen.dart';

enum UsernameCheckStatus {
  idle,
  checking,
  available,
  taken,
  invalid,
}

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _usernameController = TextEditingController();
  final _nameController = TextEditingController();
  final _studentIdController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _authService = AuthService();

  String? _selectedDepartment;
  bool _isLoading = false;
  bool _obscurePassword = true;

  // Real-time username verification state
  UsernameCheckStatus _usernameStatus = UsernameCheckStatus.idle;
  String _checkedUsername = '';
  Timer? _debounceTimer;

  final List<String> _departments = [
    'Computer Science & Engineering',
    'Electrical & Electronic Engineering',
    'Physics',
    'Mathematics',
    'Chemistry',
    'Economics',
    'Statistics',
    'Civil Engineering',
    'Mechanical Engineering',
    'Business Administration',
  ];

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _usernameController.dispose();
    _nameController.dispose();
    _studentIdController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _onUsernameChanged(String value) {
    _debounceTimer?.cancel();
    final text = value.trim().toLowerCase();

    if (text.isEmpty) {
      setState(() {
        _usernameStatus = UsernameCheckStatus.idle;
        _checkedUsername = '';
      });
      return;
    }

    // Format validation
    if (text.length < 3 ||
        text.length > 20 ||
        !RegExp(r'^[a-zA-Z0-9_]+$').hasMatch(text)) {
      setState(() {
        _usernameStatus = UsernameCheckStatus.invalid;
        _checkedUsername = text;
      });
      return;
    }

    setState(() {
      _usernameStatus = UsernameCheckStatus.checking;
      _checkedUsername = text;
    });

    // 400ms debounce
    _debounceTimer = Timer(const Duration(milliseconds: 400), () async {
      try {
        final available = await _authService.isUsernameAvailable(text);
        if (!mounted || _checkedUsername != text) return;
        setState(() {
          _usernameStatus = available
              ? UsernameCheckStatus.available
              : UsernameCheckStatus.taken;
        });
      } catch (_) {
        if (!mounted) return;
        setState(() => _usernameStatus = UsernameCheckStatus.idle);
      }
    });
  }

  Widget _buildUsernameStatusIndicator() {
    switch (_usernameStatus) {
      case UsernameCheckStatus.idle:
        return const Padding(
          padding: EdgeInsets.only(top: 6, left: 4),
          child: Text(
            '3-20 characters: lowercase letters, numbers, or underscores',
            style: TextStyle(fontSize: 12, color: Colors.grey),
          ),
        );
      case UsernameCheckStatus.checking:
        return const Padding(
          padding: EdgeInsets.only(top: 6, left: 4),
          child: Row(
            children: [
              SizedBox(
                width: 14,
                height: 14,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              SizedBox(width: 8),
              Text(
                'Checking username availability...',
                style: TextStyle(fontSize: 12, color: Colors.blueGrey),
              ),
            ],
          ),
        );
      case UsernameCheckStatus.available:
        return Padding(
          padding: const EdgeInsets.only(top: 6, left: 4),
          child: Row(
            children: [
              const Icon(Icons.check_circle, color: Colors.green, size: 16),
              const SizedBox(width: 6),
              Text(
                'Username "@$_checkedUsername" is available!',
                style: const TextStyle(
                  fontSize: 12,
                  color: Colors.green,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        );
      case UsernameCheckStatus.taken:
        return Padding(
          padding: const EdgeInsets.only(top: 6, left: 4),
          child: Row(
            children: [
              const Icon(Icons.cancel, color: Colors.red, size: 16),
              const SizedBox(width: 6),
              Text(
                'Username "@$_checkedUsername" is already taken',
                style: const TextStyle(
                  fontSize: 12,
                  color: Colors.red,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        );
      case UsernameCheckStatus.invalid:
        return const Padding(
          padding: EdgeInsets.only(top: 6, left: 4),
          child: Row(
            children: [
              Icon(Icons.error_outline, color: Colors.orange, size: 16),
              SizedBox(width: 6),
              Text(
                'Must be 3-20 letters, numbers, or underscores',
                style: TextStyle(fontSize: 12, color: Colors.orange),
              ),
            ],
          ),
        );
    }
  }

  void _register() async {
    if (!_formKey.currentState!.validate()) return;

    if (_usernameStatus != UsernameCheckStatus.available) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please choose an available username first.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    if (_selectedDepartment == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a department')),
      );
      return;
    }

    setState(() => _isLoading = true);
    try {
      final credential = await _authService.signUpWithUsernameAndEmail(
        username: _usernameController.text.trim(),
        email: _emailController.text.trim(),
        password: _passwordController.text.trim(),
        studentId: _studentIdController.text.trim(),
        department: _selectedDepartment!,
        name: _nameController.text.trim(),
      );

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Registration successful! Verification email sent.',
          ),
          backgroundColor: Colors.green,
        ),
      );

      if (credential?.user != null) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) => EmailVerificationScreen(user: credential!.user),
          ),
        );
      } else {
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Registration Failed: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Create Account')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.base,
        ),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 1. Unique Username Field
              TextFormField(
                controller: _usernameController,
                textInputAction: TextInputAction.next,
                onChanged: _onUsernameChanged,
                decoration: InputDecoration(
                  labelText: 'Username *',
                  hintText: 'e.g. sporty_alex',
                  prefixText: '@',
                  prefixIcon: const Icon(Icons.alternate_email),
                  suffixIcon: switch (_usernameStatus) {
                    UsernameCheckStatus.checking => const Padding(
                        padding: EdgeInsets.all(12),
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    UsernameCheckStatus.available => const Icon(
                        Icons.check_circle,
                        color: AppColors.success,
                      ),
                    UsernameCheckStatus.taken => const Icon(
                        Icons.cancel,
                        color: AppColors.error,
                      ),
                    UsernameCheckStatus.invalid => const Icon(
                        Icons.error_outline,
                        color: AppColors.warning,
                      ),
                    UsernameCheckStatus.idle => null,
                  },
                ),
                validator: (val) {
                  if (val == null || val.trim().isEmpty) {
                    return 'Choose a unique username';
                  }
                  if (_usernameStatus == UsernameCheckStatus.taken) {
                    return 'This username is already taken';
                  }
                  if (_usernameStatus == UsernameCheckStatus.invalid) {
                    return 'Must be 3-20 letters, numbers, or underscores';
                  }
                  return null;
                },
              )
                  .animate()
                  .fadeIn(duration: 350.ms)
                  .slideY(begin: 0.05, end: 0),
              _buildUsernameStatusIndicator(),
              const SizedBox(height: AppSpacing.base),

              // 2. Full Name (Optional)
              TextFormField(
                controller: _nameController,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'Full Name',
                  hintText: 'e.g. John Doe',
                  prefixIcon: Icon(Icons.person_outline),
                ),
              )
                  .animate()
                  .fadeIn(delay: 50.ms, duration: 350.ms)
                  .slideY(begin: 0.05, end: 0),
              const SizedBox(height: AppSpacing.base),

              // 3. Student ID
              TextFormField(
                controller: _studentIdController,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'Student ID *',
                  hintText: 'e.g. 21701001',
                  prefixIcon: Icon(Icons.badge_outlined),
                ),
                validator: (val) =>
                    val == null || val.trim().isEmpty ? 'Enter Student ID' : null,
              )
                  .animate()
                  .fadeIn(delay: 100.ms, duration: 350.ms)
                  .slideY(begin: 0.05, end: 0),
              const SizedBox(height: AppSpacing.base),

              // 4. Department
              DropdownButtonFormField<String>(
                initialValue: _selectedDepartment,
                hint: const Text('Select Department'),
                decoration: const InputDecoration(
                  labelText: 'Department *',
                  prefixIcon: Icon(Icons.school_outlined),
                ),
                items: _departments.map((dept) {
                  return DropdownMenuItem(value: dept, child: Text(dept));
                }).toList(),
                onChanged: (val) => setState(() => _selectedDepartment = val),
                validator: (val) =>
                    val == null ? 'Please select a department' : null,
              )
                  .animate()
                  .fadeIn(delay: 150.ms, duration: 350.ms)
                  .slideY(begin: 0.05, end: 0),
              const SizedBox(height: AppSpacing.base),

              // 5. Email (Supports multiple accounts with same email)
              TextFormField(
                controller: _emailController,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'Email Address *',
                  hintText: 'e.g. user@gmail.com',
                  prefixIcon: Icon(Icons.email_outlined),
                ),
                keyboardType: TextInputType.emailAddress,
                validator: (val) =>
                    val == null || !val.contains('@') ? 'Enter a valid email' : null,
              )
                  .animate()
                  .fadeIn(delay: 200.ms, duration: 350.ms)
                  .slideY(begin: 0.05, end: 0),
              const Padding(
                padding: EdgeInsets.only(top: 4, left: 4),
                child: Text(
                  'Tip: You can create multiple distinct accounts using the same Gmail/email address.',
                  style: TextStyle(fontSize: 11, color: AppColors.textMuted),
                ),
              ),
              const SizedBox(height: AppSpacing.base),

              // 6. Password
              TextFormField(
                controller: _passwordController,
                textInputAction: TextInputAction.done,
                decoration: InputDecoration(
                  labelText: 'Password *',
                  prefixIcon: const Icon(Icons.lock_outline),
                  suffixIcon: IconButton(
                    icon: Icon(
                      _obscurePassword
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                    ),
                    onPressed: () =>
                        setState(() => _obscurePassword = !_obscurePassword),
                  ),
                ),
                obscureText: _obscurePassword,
                validator: (val) =>
                    val == null || val.length < 6 ? 'Password min 6 chars' : null,
              )
                  .animate()
                  .fadeIn(delay: 250.ms, duration: 350.ms)
                  .slideY(begin: 0.05, end: 0),
              const SizedBox(height: AppSpacing.xxl),

              // Submit Button
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: AppRadius.roundedMd,
                  ),
                ),
                onPressed: _isLoading ? null : _register,
                icon: _isLoading
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.how_to_reg_outlined),
                label: Text(
                  _isLoading ? 'Registering...' : 'Register Account',
                  style: const TextStyle(fontSize: 16),
                ),
              )
                  .animate()
                  .fadeIn(delay: 300.ms, duration: 350.ms)
                  .slideY(begin: 0.08, end: 0),
              const SizedBox(height: AppSpacing.md),

              Center(
                child: TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Already have an account? Log in'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
