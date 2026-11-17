import '../../ui/interaction.dart';
import '../../ui/panels.dart';
import 'package:flutter/material.dart';
import '../../ui/theme.dart';
import '../warnings/push_permission.dart';
import '../ledger/ledger_repository.dart';
import '../ledger/ledger_screen.dart';

import '../health/health_repository.dart';
import '../health/health_screen.dart';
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
      AndroidFeedback.success();
    } catch (error) {
      if (mounted && error != AuthFailure.cancelled) {
        AndroidFeedback.failure();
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
            child: UiSkeleton(compact: true, label: 'Memeriksa sesi login'),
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
      final theme = Theme.of(context);
      final colors = theme.colorScheme;
      return Scaffold(
        body: DecoratedBox(
          decoration: const BoxDecoration(gradient: hebatHeaderGradient),
          child: SafeArea(
            bottom: false,
            child: LayoutBuilder(
              builder: (context, constraints) => SingleChildScrollView(
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraints.maxHeight),
                  child: IntrinsicHeight(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(28, 48, 28, 40),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                padding: const EdgeInsets.all(16),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(24),
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.2),
                                  ),
                                ),
                                child: const Icon(
                                  Icons.account_balance_wallet_outlined,
                                  size: 36,
                                  color: Colors.white,
                                ),
                              ),
                              const SizedBox(height: 28),
                              Text(
                                'HEBAT',
                                style: theme.textTheme.titleMedium?.copyWith(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 3,
                                ),
                              ),
                              const SizedBox(height: 16),
                              Semantics(
                                header: true,
                                child: Text(
                                  'Kenali arus kasmu',
                                  style: theme.textTheme.headlineLarge
                                      ?.copyWith(
                                        color: Colors.white,
                                        fontSize: 32,
                                        height: 1.12,
                                        fontWeight: FontWeight.w600,
                                        letterSpacing: -1.2,
                                      ),
                                ),
                              ),
                              const SizedBox(height: 16),
                              Text(
                                'Prototipe penelitian',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: Colors.white.withValues(alpha: 0.8),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Expanded(
                          child: Container(
                            padding: EdgeInsets.fromLTRB(
                              28,
                              32,
                              28,
                              bottomSpacing(context, minimum: 48),
                            ),
                            decoration: const BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.vertical(
                                top: Radius.circular(32),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text(
                                  'Mulai memahami keuanganmu',
                                  style: theme.textTheme.titleLarge?.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  'Catat pemasukan dan pengeluaran, lalu lihat perkiraan saldo ke depan.',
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
                                      style: TextStyle(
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
                                    backgroundColor: Colors.white,
                                    foregroundColor: hebatInk,
                                    side: BorderSide(color: colors.outline),
                                  ),
                                  onPressed: _busy || !widget.auth.canSignIn
                                      ? null
                                      : _signIn,
                                  icon: _busy
                                      ? const SizedBox.square(
                                          dimension: 20,
                                          child: UiSkeleton(
                                            compact: true,
                                            label: 'Sedang masuk',
                                          ),
                                        )
                                      : Image.asset(
                                          'assets/branding/google-g.png',
                                          width: 20,
                                          height: 20,
                                          excludeFromSemantics: true,
                                        ),
                                  label: Text(
                                    _busy
                                        ? 'Sedang masuk…'
                                        : 'Masuk dengan Google',
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Center(
                                  child: TextButton(
                                    onPressed: () => Navigator.of(context).push(
                                      MaterialPageRoute<void>(
                                        builder: (_) => HealthScreen(
                                          repository: widget.health,
                                        ),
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
                      ],
                    ),
                  ),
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
    FocusManager.instance.primaryFocus?.unfocus();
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
      AndroidFeedback.success();
    } catch (_) {
      AndroidFeedback.failure();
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
      AndroidFeedback.success();
    } catch (_) {
      AndroidFeedback.failure();
      if (mounted) setState(() => _signOutFailed = true);
    }
  }

  Widget _profileDesign(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFFFFFFFF),
    body: SafeArea(
      bottom: false,
      child: FutureBuilder<AccountProfile>(
        future: _profile,
        builder: (context, state) {
          final loading = state.connectionState != ConnectionState.done;
          final profile = state.data;
          return ListView(
            padding: EdgeInsets.fromLTRB(
              24,
              28,
              24,
              bottomSpacing(context, minimum: 32),
            ),
            children: [
              const Text(
                'Profil akun',
                style: TextStyle(
                  color: Color(0xFF09090B),
                  fontSize: 24,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 18),
              if (loading)
                const Center(child: UiSkeleton())
              else if (state.hasError)
                Text(switch (state.error) {
                  AuthFailure.forbidden =>
                    'Akun belum memiliki akses pilot. Hubungi peneliti.',
                  AuthFailure.unauthenticated =>
                    'Sesi tidak valid. Keluar lalu masuk kembali.',
                  AuthFailure.changed =>
                    'Akun telah berubah. Muat ulang profil.',
                  _ => 'Profil sementara tidak tersedia. Coba lagi.',
                }, style: const TextStyle(color: Color(0xFFEF4444)))
              else if (profile != null) ...[
                _profileCard(
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Akun terhubung',
                        style: TextStyle(color: Color(0xFF71717A)),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        displayValue(
                          widget.auth.currentUid,
                          fallback: 'UID akun',
                        ),
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'UID: ${displayValue(widget.auth.currentUid, fallback: '[UID akun]')}',
                      ),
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
                            ? const Color(0xFF2A9D8F)
                            : const Color(0xFFEF4444),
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
                  foregroundColor: const Color(0xFF18181B),
                  minimumSize: const Size.fromHeight(50),
                  side: const BorderSide(color: Color(0xFF18181B)),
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
                  foregroundColor: const Color(0xFFEF4444),
                  minimumSize: const Size.fromHeight(50),
                  side: const BorderSide(color: Color(0xFFEF4444)),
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
      color: const Color(0xFFFFFFFF),
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: const Color(0xFFE4E4E7)),
    ),
    child: child,
  );

  Widget _profileRow(
    String label,
    String value, {
    Color? valueColor,
  }) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(
      children: [
        Expanded(
          child: Text(label, style: const TextStyle(color: Color(0xFF71717A))),
        ),
        Flexible(
          child: Text(
            value,
            style: TextStyle(color: valueColor, fontWeight: FontWeight.w600),
          ),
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
      bottom: false,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(24, 24, 24, bottomSpacing(context)),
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
                          child: UiSkeleton(
                            compact: true,
                            label: 'Memuat profil akun',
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
