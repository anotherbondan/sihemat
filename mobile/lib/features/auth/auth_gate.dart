import 'package:flutter/material.dart';
import '../warnings/push_permission.dart';
import '../ledger/ledger_repository.dart';
import '../ledger/ledger_screen.dart';

import '../health/health_repository.dart';
import 'auth_repository.dart';
import 'profile_repository.dart';
import 'consent_gate.dart';

class AuthGate extends StatefulWidget {
  const AuthGate({
    super.key,
    required this.auth,
    required this.profiles,
    required this.health,
    this.ledger,
    this.pushPermissions,
    this.pushSession,
    this.logout,
    this.participantMode = false,
  });
  final AuthRepository auth;
  final ProfileRepository profiles;
  final HealthRepository health;
  final LedgerRepository? ledger;
  final PushPermissionGateway? pushPermissions;
  final PushSession? pushSession;
  final Future<void> Function()? logout;
  final bool participantMode;
  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> with WidgetsBindingObserver {
  late final Stream<SessionUser?> _changes = widget.auth.changes;
  late Future<HealthSnapshot> _healthCheck;
  bool _busy = false;
  String? _error;
  int _resume = 0;

  @override
  void initState() {
    super.initState();
    _healthCheck = widget.health.check();
    WidgetsBinding.instance.addObserver(this);
  }

  void _retryHealth() {
    setState(() => _healthCheck = widget.health.check());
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
          final ledger = LedgerScreen(
            key: ValueKey(user.uid),
            repository: widget.ledger!,
            logout: widget.logout ?? widget.auth.signOut,
            pushPermissions: widget.pushPermissions,
            pushSession: widget.pushSession,
            resume: _resume,
          );
          return widget.participantMode
              ? ConsentGate(
                  key: ValueKey(user.uid),
                  repository: widget.ledger!,
                  logout: widget.logout ?? widget.auth.signOut,
                  child: ledger,
                )
              : ledger;
        }
        return ProfileScreen(
          key: ValueKey('${user.uid}:$_resume'),
          auth: widget.auth,
          profiles: widget.profiles,
          logout: widget.logout,
        );
      }
      return _loginPage(context);
    },
  );

  Widget _loginPage(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFFF5F4EF),
    body: SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Container(
              constraints: const BoxConstraints(minHeight: 780),
              padding: const EdgeInsets.fromLTRB(24, 28, 24, 34),
              decoration: BoxDecoration(
                color: const Color(0xFFF0E7D9),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x16000000),
                    blurRadius: 8,
                    offset: Offset(0, 2),
                  ),
                ],
              ),
              child: FutureBuilder<HealthSnapshot>(
                future: _healthCheck,
                builder: (context, healthState) {
                  final health = healthState.data;
                  final checking =
                      healthState.connectionState != ConnectionState.done;
                  final backendReady = health?.ready == true;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text('Selamat datang'),
                      const SizedBox(height: 24),
                      const Text(
                        'HEBAT',
                        style: TextStyle(
                          color: Color(0xFF6E1D2D),
                          fontSize: 38,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -1,
                        ),
                      ),
                      const SizedBox(height: 22),
                      const Text(
                        'Kelola arus kas saat pemasukan tidak selalu tetap.',
                        style: TextStyle(
                          color: Color(0xFF241318),
                          fontSize: 18,
                          height: 1.35,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFBF7F1),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: const Color(0xFFDCCFC0)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text.rich(
                              TextSpan(
                                text: 'Firebase/auth: ',
                                style: const TextStyle(
                                  color: Color(0xFF765E5B),
                                  fontSize: 15,
                                ),
                                children: [
                                  TextSpan(
                                    text: widget.auth.canSignIn
                                        ? 'terkonfigurasi'
                                        : 'belum terkonfigurasi',
                                    style: TextStyle(
                                      color: widget.auth.canSignIn
                                          ? const Color(0xFF216B54)
                                          : const Color(0xFFB12720),
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              checking
                                  ? 'Backend: memeriksa…'
                                  : 'Backend: ${backendReady ? 'terhubung' : 'belum siap'}',
                              style: TextStyle(
                                color: backendReady
                                    ? const Color(0xFF216B54)
                                    : const Color(0xFF765E5B),
                                fontSize: 15,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (_error != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 12),
                          child: Text(
                            _error!,
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: Color(0xFFB12720)),
                          ),
                        ),
                      if (!widget.auth.canSignIn)
                        const Padding(
                          padding: EdgeInsets.only(top: 12),
                          child: Text(
                            'Login belum tersedia pada build ini. Konfigurasi Firebase diperlukan.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: Color(0xFFB12720)),
                          ),
                        ),
                      const SizedBox(height: 14),
                      FilledButton(
                        onPressed: _busy || !widget.auth.canSignIn
                            ? null
                            : _signIn,
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF6E1D2D),
                          minimumSize: const Size.fromHeight(50),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: _busy
                            ? const SizedBox(
                                height: 20,
                                width: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Text('Masuk dengan Google'),
                      ),
                      const SizedBox(height: 10),
                      OutlinedButton(
                        onPressed: checking
                            ? null
                            : () async {
                                await Navigator.of(
                                  context,
                                ).pushNamed('/health');
                                if (mounted) _retryHealth();
                              },
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFF6E1D2D),
                          minimumSize: const Size.fromHeight(50),
                          side: const BorderSide(color: Color(0xFF6E1D2D)),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: const Text('Periksa koneksi'),
                      ),
                      const SizedBox(height: 24),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({
    super.key,
    required this.auth,
    required this.profiles,
    this.logout,
    this.ledger,
    this.deletedLogout,
  });
  final AuthRepository auth;
  final ProfileRepository profiles;
  final Future<void> Function()? logout;
  final LedgerRepository? ledger;
  final Future<void> Function()? deletedLogout;
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  late Future<AccountProfile> _profile = widget.profiles.load();
  bool _signingOut = false;
  bool _signOutFailed = false;
  bool _deletingAccount = false;
  String? _deleteError;
  LedgerOperation? _deleteOperation;

  Future<void> _deleteAccount() async {
    final confirmed =
        _deleteOperation != null ||
        await showDialog<bool>(
              context: context,
              builder: (context) => AlertDialog(
                title: const Text('Hapus akun dan data aplikasi?'),
                content: const Text(
                  'Transaksi, jadwal, chat, draft, preferensi dan perangkat akun ini dihapus. Tindakan ini tidak dapat dibatalkan. Penghapusan pada backup mengikuti prosedur retensi tim; salinan provider mengikuti kebijakannya.',
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: const Text('Batal'),
                  ),
                  FilledButton(
                    onPressed: () => Navigator.pop(context, true),
                    child: const Text('Konfirmasi hapus akun'),
                  ),
                ],
              ),
            ) ==
            true;
    if (!confirmed || !mounted) return;
    _deleteOperation ??= LedgerOperation('DELETE', 'account?confirm=true', {});
    setState(() {
      _deletingAccount = true;
      _deleteError = null;
    });
    try {
      final result = await widget.ledger!.save(_deleteOperation!);
      if (result['deleted'] != true) throw LedgerFailure.unavailable;
      await (widget.deletedLogout ?? widget.auth.signOut)();
    } catch (_) {
      if (mounted) {
        setState(
          () => _deleteError =
              'Penghapusan atau penutupan sesi belum terkonfirmasi. Coba lagi.',
        );
      }
    } finally {
      if (mounted) setState(() => _deletingAccount = false);
    }
  }

  Future<void> _logout() async {
    setState(() {
      _signingOut = true;
      _signOutFailed = false;
    });
    try {
      await (widget.logout ?? widget.auth.signOut)();
    } catch (_) {
      if (mounted) setState(() => _signOutFailed = true);
    }
  }

  Widget _profileDesign(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFFEFE6DA),
    body: SafeArea(
      child: FutureBuilder<AccountProfile>(
        future: _profile,
        builder: (context, state) {
          final loading = state.connectionState != ConnectionState.done;
          final profile = state.data;
          return ListView(
            padding: const EdgeInsets.fromLTRB(24, 28, 24, 32),
            children: [
              const Text(
                'Profil akun',
                style: TextStyle(
                  color: Color(0xFF241318),
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 18),
              if (loading)
                const Center(child: CircularProgressIndicator())
              else if (state.hasError)
                Text(switch (state.error) {
                  AuthFailure.forbidden =>
                    'Akun belum memiliki akses pilot. Hubungi peneliti.',
                  AuthFailure.unauthenticated =>
                    'Sesi tidak valid. Keluar lalu masuk kembali.',
                  AuthFailure.changed =>
                    'Akun telah berubah. Muat ulang profil.',
                  _ => 'Profil sementara tidak tersedia. Coba lagi.',
                }, style: const TextStyle(color: Color(0xFFB12720)))
              else if (profile != null) ...[
                _profileCard(
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Akun terhubung',
                        style: TextStyle(color: Color(0xFF765E5B)),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        widget.auth.currentUid ?? 'UID akun',
                        style: const TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text('UID: ${widget.auth.currentUid ?? '[UID akun]'}'),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                _profileCard(
                  Column(
                    children: [
                      _profileRow('Zona waktu: ${profile.timezone}', ''),
                      _profileRow(
                        'Status profil',
                        profile.onboardingComplete
                            ? 'Lengkap'
                            : 'Belum lengkap',
                        valueColor: profile.onboardingComplete
                            ? const Color(0xFF216B54)
                            : const Color(0xFFB12720),
                      ),
                      _profileRow(
                        'Revisi data finansial',
                        '${profile.financialRevision}',
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 14),
              OutlinedButton(
                onPressed: loading
                    ? null
                    : () => setState(() => _profile = widget.profiles.load()),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF6E1D2D),
                  minimumSize: const Size.fromHeight(50),
                  side: const BorderSide(color: Color(0xFF6E1D2D)),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: const Text('Muat ulang profil'),
              ),
              const SizedBox(height: 10),
              if (widget.ledger != null) ...[
                if (_deleteError != null) Text(_deleteError!),
                OutlinedButton(
                  onPressed: _signingOut || _deletingAccount
                      ? null
                      : _deleteAccount,
                  child: Text(
                    _deletingAccount
                        ? 'Menghapus akun…'
                        : 'Hapus akun dan data',
                  ),
                ),
              ],
              OutlinedButton(
                onPressed: _signingOut ? null : _logout,
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFFC52B1D),
                  minimumSize: const Size.fromHeight(50),
                  side: const BorderSide(color: Color(0xFFC52B1D)),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: Text(_signingOut ? 'Keluar…' : 'Keluar'),
              ),
            ],
          );
        },
      ),
    ),
  );

  Widget _profileCard(Widget child) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: const Color(0xFFFBF7F1),
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: const Color(0xFFDCCFC0)),
    ),
    child: child,
  );

  Widget _profileRow(String label, String value, {Color? valueColor}) =>
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: const TextStyle(color: Color(0xFF765E5B)),
              ),
            ),
            Text(
              value,
              style: TextStyle(color: valueColor, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) =>
      _signingOut ? _legacyProfile(context) : _profileDesign(context);

  Widget _legacyProfile(BuildContext context) => Scaffold(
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
