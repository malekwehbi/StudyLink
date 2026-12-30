import 'package:flutter/material.dart';

import '../services/api_service.dart';
import '../widgets/captcha_widget.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _captchaKey = GlobalKey<CaptchaWidgetState>();

  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();
  final _codeController = TextEditingController();

  String _role = 'student';
  String _captchaId = '';
  String _captchaAnswer = '';
  String _verificationToken = '';

  int _verificationId = 0;

  bool _hidePassword = true;
  bool _loading = false;
  bool _codeSent = false;
  bool _emailVerified = false;

  void showMessage(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  bool validEmail(String email) {
    return RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email.trim());
  }

  Future<void> sendCode() async {
    if (_loading) return;

    if (!validEmail(_emailController.text)) {
      showMessage('Enter a valid email address.');
      return;
    }

    if (_captchaId.isEmpty || _captchaAnswer.isEmpty) {
      showMessage('Please complete the CAPTCHA.');
      return;
    }

    setState(() => _loading = true);

    try {
      final response = await ApiService.post('send_verification.php', {
        'email': _emailController.text.trim(),
        'captcha_id': _captchaId,
        'captcha_answer': _captchaAnswer,
      });

      if (!mounted) return;

      if (response['success'] == true) {
        setState(() {
          _verificationId = int.parse(
            response['data']['verification_id'].toString(),
          );
          _codeSent = true;
        });

        showMessage('Verification code sent.');
      } else {
        showMessage(response['message'].toString());
      }
    } catch (e) {
      if (mounted) {
        showMessage('Unable to connect to the server.');
      }
    } finally {
      if (mounted) {
        setState(() => _loading = false);

        if (!_codeSent) {
          _captchaKey.currentState?.refreshCaptcha();
        }
      }
    }
  }

  Future<void> verifyEmail() async {
    if (_loading) return;

    if (!RegExp(r'^[0-9]{6}$').hasMatch(_codeController.text.trim())) {
      showMessage('Enter the 6-digit code.');
      return;
    }

    setState(() => _loading = true);

    try {
      final response = await ApiService.post('verify_email.php', {
        'email': _emailController.text.trim(),
        'code': _codeController.text.trim(),
        'verification_id': _verificationId,
      });

      if (!mounted) return;

      if (response['success'] == true) {
        setState(() {
          _emailVerified = true;
          _verificationToken = response['data']['verification_token']
              .toString();
        });

        showMessage('Email verified successfully.');
      } else {
        showMessage(response['message'].toString());
      }
    } catch (e) {
      if (mounted) {
        showMessage('Unable to connect to the server.');
      }
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> register() async {
    if (_loading) return;

    if (!_formKey.currentState!.validate()) return;

    if (!_emailVerified) {
      showMessage('Please verify your email first.');
      return;
    }

    setState(() => _loading = true);

    try {
      final response = await ApiService.post('register.php', {
        'full_name': _nameController.text.trim(),
        'email': _emailController.text.trim(),
        'password': _passwordController.text,
        'role': _role,
        'verification_id': _verificationId,
        'verification_token': _verificationToken,
      });

      if (!mounted) return;

      if (response['success'] == true) {
        showMessage('Account created successfully.');
        Navigator.pop(context);
      } else {
        showMessage(response['message'].toString());
      }
    } catch (e) {
      if (mounted) {
        showMessage('Unable to connect to the server.');
      }
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  void resetVerification() {
    setState(() {
      _codeSent = false;
      _emailVerified = false;
      _verificationId = 0;
      _verificationToken = '';
      _captchaId = '';
      _captchaAnswer = '';
      _codeController.clear();
    });
  }

  InputDecoration decoration(String label, IconData icon) {
    return InputDecoration(
      labelText: label,
      prefixIcon: Icon(icon),
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    _codeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FB),
      appBar: AppBar(
        title: const Text('Create Account'),
        backgroundColor: Colors.transparent,
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Icon(
                      Icons.school_rounded,
                      size: 75,
                      color: Color(0xFF2563EB),
                    ),

                    const SizedBox(height: 15),

                    const Text(
                      'Join StudyLink',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 30,
                        fontWeight: FontWeight.bold,
                      ),
                    ),

                    const SizedBox(height: 8),

                    const Text(
                      'Start your learning journey today.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.grey),
                    ),

                    const SizedBox(height: 30),

                    TextFormField(
                      controller: _nameController,
                      decoration: decoration('Full Name', Icons.person_outline),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Enter your full name';
                        }
                        return null;
                      },
                    ),

                    const SizedBox(height: 16),

                    TextFormField(
                      controller: _emailController,
                      enabled: !_codeSent && !_loading,
                      keyboardType: TextInputType.emailAddress,
                      decoration: decoration(
                        'Email Address',
                        Icons.email_outlined,
                      ),
                      validator: (value) {
                        if (!validEmail(value ?? '')) {
                          return 'Enter a valid email';
                        }
                        return null;
                      },
                    ),

                    const SizedBox(height: 16),

                    if (!_codeSent && !_emailVerified) ...[
                      CaptchaWidget(
                        key: _captchaKey,
                        onChanged: (id, answer) {
                          _captchaId = id;
                          _captchaAnswer = answer;
                        },
                      ),

                      const SizedBox(height: 15),

                      OutlinedButton(
                        onPressed: _loading ? null : sendCode,
                        child: const Text('Send Verification Code'),
                      ),
                    ],

                    if (_codeSent && !_emailVerified) ...[
                      TextFormField(
                        controller: _codeController,
                        keyboardType: TextInputType.number,
                        maxLength: 6,
                        decoration: decoration(
                          'Verification Code',
                          Icons.pin_outlined,
                        ),
                      ),

                      OutlinedButton(
                        onPressed: _loading ? null : verifyEmail,
                        child: const Text('Verify Email'),
                      ),
                    ],

                    if (_emailVerified)
                      const ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(Icons.check_circle, color: Colors.green),
                        title: Text(
                          'Email Verified',
                          style: TextStyle(color: Colors.green),
                        ),
                      ),

                    if (_codeSent)
                      TextButton(
                        onPressed: _loading ? null : resetVerification,
                        child: const Text('Change Email / Request New Code'),
                      ),

                    const SizedBox(height: 16),

                    DropdownButtonFormField<String>(
                      initialValue: _role,
                      isExpanded: true,
                      decoration: decoration(
                        'Account Type',
                        Icons.people_outline,
                      ),
                      items: const [
                        DropdownMenuItem(
                          value: 'student',
                          child: Text('Student (Help-Seeker)'),
                        ),
                        DropdownMenuItem(
                          value: 'tutor',
                          child: Text('Peer Tutor (Helper)'),
                        ),
                      ],
                      onChanged: _loading
                          ? null
                          : (value) {
                              if (value != null) {
                                setState(() => _role = value);
                              }
                            },
                    ),

                    const SizedBox(height: 16),

                    TextFormField(
                      controller: _passwordController,
                      obscureText: _hidePassword,
                      decoration: decoration('Password', Icons.lock_outline)
                          .copyWith(
                            suffixIcon: IconButton(
                              icon: Icon(
                                _hidePassword
                                    ? Icons.visibility_off
                                    : Icons.visibility,
                              ),
                              onPressed: () {
                                setState(() {
                                  _hidePassword = !_hidePassword;
                                });
                              },
                            ),
                          ),
                      validator: (value) {
                        if (value == null || value.length < 8) {
                          return 'Password must contain at least 8 characters';
                        }
                        return null;
                      },
                    ),

                    const SizedBox(height: 16),

                    TextFormField(
                      controller: _confirmController,
                      obscureText: _hidePassword,
                      decoration: decoration(
                        'Confirm Password',
                        Icons.lock_outline,
                      ),
                      validator: (value) {
                        if (value != _passwordController.text) {
                          return 'Passwords do not match';
                        }
                        return null;
                      },
                    ),

                    const SizedBox(height: 25),

                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF2563EB),
                        foregroundColor: Colors.white,
                        minimumSize: const Size(double.infinity, 55),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onPressed: _loading || !_emailVerified ? null : register,
                      child: const Text(
                        'Create Account',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),

                    if (_loading) ...[
                      const SizedBox(height: 15),
                      const LinearProgressIndicator(),
                    ],

                    const SizedBox(height: 15),

                    TextButton(
                      onPressed: _loading ? null : () => Navigator.pop(context),
                      child: const Text('Already have an account? Sign In'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
