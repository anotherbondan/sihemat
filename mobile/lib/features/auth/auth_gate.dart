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
      final theme = Theme.of(context);
      final colors = theme.colorScheme;
      return Scaffold(
        body: SafeArea(
          child: Align(
            alignment: Alignment.topCenter,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(28, 64, 28, 32),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 400),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'HEBAT',
                      style: theme.textTheme.titleLarge?.copyWith(
                        color: colors.primary,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 2,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Prototipe penelitian',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                        letterSpacing: 0.4,
                      ),
                    ),
                    const SizedBox(height: 56),
                    Semantics(
                      header: true,
                      child: Text(
                        'Kenali arus kasmu',
                        style: theme.textTheme.headlineLarge?.copyWith(
                          fontSize: 36,
                          height: 1.15,
                          fontWeight: FontWeight.w600,
                          letterSpacing: -1,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Catat pemasukan dan pengeluaran, lalu lihat '
                      'perkiraan saldo ke depan.',
                      style: theme.textTheme.bodyLarge?.copyWith(
                        height: 1.6,
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 32),
                    if (!widget.auth.canSignIn)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: Text(
                          'Login belum tersedia pada versi uji ini.',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ),
                    if (_error != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: Semantics(
                          liveRegion: true,
                          child: Text(
                            _error!,
                            style: TextStyle(color: colors.error),
                          ),
                        ),
                      ),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFFF2F2F2),
                        foregroundColor: const Color(0xFF1F1F1F),
                        side: BorderSide(color: colors.outlineVariant),
                      ),
                      onPressed: _busy || !widget.auth.canSignIn
                          ? null
                          : _signIn,
                      icon: _busy
                          ? const SizedBox.square(
                              dimension: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                semanticsLabel: 'Sedang masuk',
                              ),
                            )
                          : Image.asset(
                              'assets/branding/google-g.png',
                              width: 20,
                              height: 20,
                              excludeFromSemantics: true,
                            ),
                      label: Text(
                        _busy ? 'Sedang masuk…' : 'Masuk dengan Google',
                      ),
                    ),
                    const SizedBox(height: 12),
                    Center(
                      child: TextButton(
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) =>
                                HealthScreen(repository: widget.health),
                          ),
                        ),
                        style: TextButton.styleFrom(
                          foregroundColor: colors.onSurfaceVariant,
                          minimumSize: const Size(48, 48),
                        ),
                        child: const Text('Periksa koneksi'),
                      ),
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
