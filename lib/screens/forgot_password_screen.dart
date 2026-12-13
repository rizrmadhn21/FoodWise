import 'package:flutter/material.dart';

import '../services/auth_service.dart';
import '../theme/app_theme.dart';

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({
    super.key,
    required this.authService,
    required this.onBackToLogin,
    this.recoveryMode = false,
  });

  final AuthService authService;
  final VoidCallback onBackToLogin;
  final bool recoveryMode;

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmationController = TextEditingController();
  bool _submitted = false;
  bool _loading = false;
  bool _recoveryComplete = false;

  @override
  void initState() {
    super.initState();
    _recoveryComplete = false;
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _confirmationController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);
    try {
      await widget.authService.requestPasswordReset(
        email: _emailController.text,
      );
      if (!mounted) return;
      setState(() => _submitted = true);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Permintaan reset gagal: ${authErrorMessage(error)}'),
        ),
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _saveNewPassword() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);
    try {
      await widget.authService.updatePassword(
        password: _passwordController.text,
      );
      if (mounted) setState(() => _recoveryComplete = true);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Password belum berhasil diperbarui: ${authErrorMessage(error)}',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _backToLogin() async {
    if (widget.recoveryMode) {
      try {
        await widget.authService.logout();
      } catch (error) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Gagal menutup sesi pemulihan: ${authErrorMessage(error)}',
            ),
          ),
        );
        return;
      }
    }
    if (mounted) widget.onBackToLogin();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Kembali ke masuk',
          onPressed: _backToLogin,
          icon: const Icon(Icons.arrow_back_rounded),
        ),
        title: const Text('Lupa password'),
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset('assets/images/login_background.jpeg', fit: BoxFit.cover),
          ColoredBox(
            color: (isDark ? Colors.black : Colors.white).withValues(
              alpha: isDark ? 0.48 : 0.4,
            ),
          ),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 440),
                  child: Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(AppTheme.cardRadius),
                    ),
                    child: Theme(
                      data: AppTheme.lightTheme,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _wordmark(),
                          const SizedBox(height: 24),
                          widget.recoveryMode
                              ? (_recoveryComplete
                                    ? _recoveryDone()
                                    : _newPasswordForm())
                              : (_submitted ? _hasil() : _form()),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _wordmark() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.start,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Transform.translate(
          offset: const Offset(0, -8),
          child: SizedBox(
            width: 52,
            height: 52,
            child: Image.asset(
              'assets/images/foodwise_bag_logo.png',
              fit: BoxFit.cover,
              semanticLabel: 'Logo FoodWise',
            ),
          ),
        ),
        const SizedBox(width: 8),
        ShaderMask(
          shaderCallback: (bounds) => const LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: AppTheme.greenGradient,
          ).createShader(bounds),
          blendMode: BlendMode.srcIn,
          child: const Text(
            'foodwise',
            style: TextStyle(
              color: Colors.white,
              fontSize: 24,
              fontWeight: FontWeight.w800,
              letterSpacing: -1.1,
            ),
          ),
        ),
      ],
    );
  }

  Widget _form() {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Atur ulang password',
            style: Theme.of(context).textTheme.headlineSmall
                ?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Text(
            'Masukkan email untuk menerima tautan pemulihan akun.',
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 24),
          TextFormField(
            controller: _emailController,
            keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(
              labelText: 'Email',
              prefixIcon: Icon(Icons.email_outlined),
            ),
            validator: (value) {
              final email = value?.trim() ?? '';
              if (email.isEmpty) return 'Email wajib diisi.';
              if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email)) {
                return 'Masukkan format email yang valid.';
              }
              return null;
            },
          ),
          const SizedBox(height: 18),
          FilledButton(
            onPressed: _loading ? null : _submit,
            child: _loading
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Kirim tautan reset'),
          ),
        ],
      ),
    );
  }

  Widget _hasil() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Icon(
          Icons.info_outline_rounded,
          size: 52,
          color: Theme.of(context).colorScheme.primary,
        ),
        const SizedBox(height: 16),
        Text(
          'Periksa email Anda',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleLarge
              ?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        const Text(
          'Permintaan reset diterima. Jika email terdaftar, tautan pemulihan '
          'akan dikirim. Buka tautan tersebut di perangkat ini untuk membuat '
          'password baru.',
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 24),
        FilledButton(
          onPressed: widget.onBackToLogin,
          child: const Text('Kembali ke Masuk'),
        ),
      ],
    );
  }

  Widget _newPasswordForm() {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Buat password baru',
            style: Theme.of(context).textTheme.headlineSmall
                ?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          const Text('Tautan pemulihan terverifikasi. Masukkan password baru.'),
          const SizedBox(height: 24),
          TextFormField(
            controller: _passwordController,
            obscureText: true,
            decoration: const InputDecoration(labelText: 'Password baru'),
            validator: _validatePassword,
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _confirmationController,
            obscureText: true,
            decoration: const InputDecoration(labelText: 'Konfirmasi password'),
            validator: (value) {
              if (value != _passwordController.text) {
                return 'Konfirmasi password belum sama.';
              }
              return null;
            },
          ),
          const SizedBox(height: 18),
          FilledButton(
            onPressed: _loading ? null : _saveNewPassword,
            child: _loading
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Simpan password baru'),
          ),
        ],
      ),
    );
  }

  Widget _recoveryDone() => Column(
    children: [
      Icon(
        Icons.check_circle_outline,
        size: 52,
        color: Theme.of(context).colorScheme.primary,
      ),
      const SizedBox(height: 16),
      Text(
        'Password berhasil diperbarui',
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.titleLarge
            ?.copyWith(fontWeight: FontWeight.bold),
      ),
      const SizedBox(height: 24),
      FilledButton(
        onPressed: () async {
          await _backToLogin();
        },
        child: const Text('Kembali ke Masuk'),
      ),
    ],
  );

  String? _validatePassword(String? value) {
    if (value == null || value.length < 8) {
      return 'Password minimal 8 karakter.';
    }
    return null;
  }
}
