import 'dart:convert';

import 'package:flutter/material.dart';

import '../services/api_service.dart';

class CaptchaWidget extends StatefulWidget {
  final void Function(String id, String answer) onChanged;

  const CaptchaWidget({super.key, required this.onChanged});

  @override
  State<CaptchaWidget> createState() => CaptchaWidgetState();
}

class CaptchaWidgetState extends State<CaptchaWidget> {
  final _controller = TextEditingController();

  String _captchaId = '';
  String? _image;
  String? _error;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    refreshCaptcha();
  }

  Future<void> refreshCaptcha() async {
    if (_loading) return;

    setState(() {
      _loading = true;
      _error = null;
      _image = null;
      _captchaId = '';
    });

    _controller.clear();
    widget.onChanged('', '');

    try {
      final response = await ApiService.get('captcha.php');

      if (!mounted) return;

      if (response['success'] == true) {
        final data = response['data'];

        setState(() {
          _captchaId = data['captcha_id'];
          _image = data['image'];
        });

        widget.onChanged(_captchaId, '');
      } else {
        setState(() {
          _error = response['message']?.toString() ?? 'Unable to load CAPTCHA.';
        });
      }
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _error = 'Unable to connect to the server.';
      });
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Security Verification',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),

        const SizedBox(height: 10),

        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.grey.shade300),
          ),
          child: Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 80,
                  child: _loading
                      ? const Center(child: CircularProgressIndicator())
                      : _image != null
                      ? Image.memory(base64Decode(_image!), fit: BoxFit.contain)
                      : Center(
                          child: Text(
                            _error ?? 'CAPTCHA unavailable',
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: Colors.red),
                          ),
                        ),
                ),
              ),

              IconButton(
                onPressed: _loading ? null : refreshCaptcha,
                icon: const Icon(Icons.refresh),
                tooltip: 'Refresh CAPTCHA',
              ),
            ],
          ),
        ),

        const SizedBox(height: 12),

        TextFormField(
          controller: _controller,
          enabled: _image != null && !_loading,
          textCapitalization: TextCapitalization.characters,
          decoration: InputDecoration(
            labelText: 'Enter CAPTCHA',
            prefixIcon: const Icon(Icons.security),
            filled: true,
            fillColor: Colors.white,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
          ),
          onChanged: (value) {
            widget.onChanged(_captchaId, value.trim());
          },
          validator: (value) {
            if (_captchaId.isEmpty) {
              return 'CAPTCHA is unavailable';
            }

            if (value == null || value.trim().isEmpty) {
              return 'Enter the CAPTCHA';
            }

            return null;
          },
        ),
      ],
    );
  }
}
