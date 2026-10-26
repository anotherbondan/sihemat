import 'package:flutter/material.dart';
import '../warnings/push_permission.dart';
import '../ledger/ledger_repository.dart';
import '../ledger/ledger_screen.dart';

import '../health/health_repository.dart';
import '../health/health_screen.dart';
import 'auth_repository.dart';
import 'profile_repository.dart';

class AuthGate extends StatefulWidget {
  const AuthGate({
    super.key,
    required this.auth,
    required this.profiles,
    required this.health,
    this.ledger,
    this.pushPermissions,
  });
  final AuthRepository auth;
  final ProfileRepository profiles;
  final HealthRepository health;
  final LedgerRepository? ledger;
  final PushPermissionGateway? pushPermissions;
  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> with WidgetsBindingObserver {
  late final Stream<SessionUser?> _changes = widget.auth.changes;
  bool _busy = false;
  String? _error;
  int _resume = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      setState(() => _resume++);
    }
  }

  Future<void> _signIn() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.auth.signIn();
    } catch (error) {
      if (mounted && error != AuthFailure.cancelled) {
        setState(
          () =>
              _error = 'Login belum berhasil. Periksa koneksi atau coba lagi.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<SessionUser?>(
    stream: _changes,
    builder: (context, state) {
      if (state.connectionState == ConnectionState.waiting) {
        return const Scaffold(
          body: Center(
            child: CircularProgressIndicator(
              semanticsLabel: 'Memeriksa sesi login',
            ),
          ),
        );
      }
      final user = state.data;
      if (user != null && !state.hasError) {
        if (widget.ledger != null) {
          return LedgerScreen(
            key: ValueKey(user.uid),
            repository: widget.ledger!,
            logout: widget.auth.signOut,
            pushPermissions: widget.pushPermissions,
            resume: _resume,
          );
        }
        return ProfileScreen(
          key: ValueKey('${user.uid}:$_resume'),
          auth: widget.auth,
          profiles: widget.profiles,
        );
      }
      return Scaffold(
        appBar: AppBar(title: const Text('HEBAT')),
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Selamat datang',
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Prototipe penelitian untuk memahami arus kas. '
                      'Masuk dengan Google untuk membuka profil akun Anda.',
                    ),
                    const SizedBox(height: 24),
                    if (!widget.auth.canSignIn)
                      const Text(
                        'Login belum tersedia pada build ini. Konfigurasi Firebase diperlukan.',
                      ),
                    if (_error != null) Text(_error!),
                    if (_busy) const Center(child: CircularProgressIndicator()),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: _busy || !widget.auth.canSignIn
                          ? null
                          : _signIn,
                      child: const Text('Masuk dengan Google'),
                    ),
                    const SizedBox(height: 12),
                    TextButton(
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) =>
                              HealthScreen(repository: widget.health),
                        ),
                      ),
                      child: const Text('Periksa koneksi'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key, required this.auth, required this.profiles});
  final AuthRepository auth;
  final ProfileRepository profiles;
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  late Future<AccountProfile> _profile = widget.profiles.load();
  bool _signingOut = false;
  bool _signOutFailed = false;

  Future<void> _logout() async {
    setState(() {
      _signingOut = true;
      _signOutFailed = false;
    });
    try {
      await widget.auth.signOut();
    } catch (_) {
      if (mounted) setState(() => _signOutFailed = true);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Profil akun')),
    body: SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: _signingOut
            ? Column(
                children: [
                  Text(
                    _signOutFailed
                        ? 'Keluar belum selesai. Coba lagi.'
                        : 'Menutup sesi…',
                  ),
                  if (_signOutFailed)
                    FilledButton(
                      onPressed: _logout,
                      child: const Text('Coba keluar lagi'),
                    ),
                ],
              )
            : FutureBuilder<AccountProfile>(
                future: _profile,
                builder: (context, state) {
                  final loading = state.connectionState != ConnectionState.done;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (loading)
                        const Center(
                          child: CircularProgressIndicator(
                            semanticsLabel: 'Memuat profil akun',
                          ),
                        )
                      else if (state.hasError)
                        Text(switch (state.error) {
                          AuthFailure.forbidden =>
                            'Akun belum memiliki akses pilot. Hubungi peneliti.',
                          AuthFailure.unauthenticated =>
                            'Sesi tidak valid. Keluar lalu masuk kembali.',
                          AuthFailure.changed =>
                            'Akun telah berubah. Muat ulang profil.',
                          _ => 'Profil sementara tidak tersedia. Coba lagi.',
                        })
                      else if (state.data case final profile?) ...[
                        Text(
                          'Akun terhubung',
                          style: Theme.of(context).textTheme.headlineSmall,
                        ),
                        const SizedBox(height: 16),
                        Text('Zona waktu: ${profile.timezone}'),
                        const SizedBox(height: 12),
                        const Text(
                          'Pencatatan transaksi belum tersedia pada versi ini.',
                        ),
                      ],
                      const SizedBox(height: 24),
                      OutlinedButton(
                        onPressed: loading
                            ? null
                            : () {
                                final next = widget.profiles.load();
                                setState(() {
                                  _profile = next;
                                });
                              },
                        child: const Text('Muat ulang profil'),
                      ),
                      const SizedBox(height: 12),
                      FilledButton(
                        onPressed: _logout,
                        child: const Text('Keluar'),
                      ),
                    ],
                  );
                },
              ),
      ),
    ),
  );
}
