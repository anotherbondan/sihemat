import '../../ui/interaction.dart';
import 'package:flutter/material.dart';
import '../../ui/panels.dart';
import '../ledger/ledger_repository.dart';

String? _accessFailureMessage(Object failure) => switch (failure) {
  LedgerFailure.accessDenied =>
    'Akun ini belum memiliki akses. Hubungi peneliti atau gunakan akun Google lain.',
  LedgerFailure.unauthorized || LedgerFailure.changed =>
    'Sesi login berakhir atau berubah. Keluar lalu masuk kembali dengan akun Google.',
  _ => null,
};

/// The backend independently enforces the current notice on participant routes.
class ConsentGate extends StatefulWidget {
  const ConsentGate({
    super.key,
    required this.repository,
    required this.child,
    required this.logout,
    this.onAccepted,
  });
  final LedgerRepository repository;
  final Widget child;
  final Future<void> Function() logout;
  final VoidCallback? onAccepted;
  @override
  State<ConsentGate> createState() => _ConsentGateState();
}

class _ConsentGateState extends State<ConsentGate> {
  Map<String, dynamic>? notice;
  String? error;
  bool busy = false, checked = false;
  LedgerOperation? pending;
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final value = await widget.repository.read('consent');
      if (value['accepted'] is! bool ||
          value['required'] is! bool ||
          value['version'] is! String) {
        throw LedgerFailure.unavailable;
      }
      if (mounted) {
        setState(() {
          notice = value;
          checked = false;
          pending = null;
        });
        if (value['accepted'] == true || value['required'] == false) {
          widget.onAccepted?.call();
        }
      }
    } catch (failure) {
      if (mounted) {
        setState(
          () => error =
              _accessFailureMessage(failure) ??
              'Pemberitahuan belum dapat dimuat. Periksa koneksi lalu coba lagi.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _accept() async {
    pending ??= LedgerOperation('POST', 'consent', {
      'version': notice!['version'],
      'accepted': true,
    });
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final value = await widget.repository.save(pending!);
      if (value['accepted'] != true) throw LedgerFailure.unavailable;
      AndroidFeedback.success();
      if (mounted) {
        setState(() {
          notice = value;
          pending = null;
        });
        widget.onAccepted?.call();
      }
    } catch (failure) {
      AndroidFeedback.failure();
      if (mounted) {
        setState(
          () => error =
              _accessFailureMessage(failure) ??
              'Persetujuan belum terkonfirmasi. Muat ulang jika pemberitahuan berubah.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _exit() async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await widget.logout();
    } catch (_) {
      if (mounted) setState(() => error = 'Keluar belum selesai. Coba lagi.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (notice != null &&
        (notice!['accepted'] == true || notice!['required'] == false)) {
      return widget.child;
    }
    return Scaffold(
      appBar: AppBar(
        flexibleSpace: const UiHeaderBackdrop(),
        title: const Text('Persetujuan peserta'),
        actions: [
          Semantics(
            label: Overlay.maybeOf(context) == null
                ? 'Muat ulang pemberitahuan'
                : null,
            child: IconButton(
              tooltip: Overlay.maybeOf(context) == null
                  ? null
                  : 'Muat ulang pemberitahuan',
              onPressed: busy || pending != null ? null : _load,
              icon: const Icon(Icons.refresh_rounded),
            ),
          ),
        ],
      ),
      body: UiPageBody(
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(24, 28, 24, bottomSpacing(context)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (busy) const UiSkeleton(),
              if (error != null) Text(error!),
              if (notice != null) ...[
                UiPanel(
                  title: 'Pemberitahuan penelitian',
                  icon: Icons.info_outline,
                  children: [Text(notice!['notice'] as String)],
                ),
                UiPanel(
                  title: 'Data dan privasi',
                  icon: Icons.privacy_tip_outlined,
                  children: [
                    Text('Kontak peneliti: ${notice!['contact']}'),
                    Text(
                      'Retensi materi penelitian: ${notice!['research_material_retention']}',
                    ),
                    Text(notice!['operational_retention'] as String),
                    const SizedBox(height: 16),
                    const Text(
                      'AI hanya mengusulkan draft. Periksa hasil sebelum konfirmasi. Izin mikrofon dan push bersifat opsional. Layanan suara perangkat dapat mengirim audio ke layanan remote; aplikasi tidak menyimpan audio permanen.',
                    ),
                  ],
                ),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  value: checked,
                  onChanged: busy || pending != null
                      ? null
                      : (v) => setState(() => checked = v!),
                  title: const Text(
                    'Saya sudah membaca dan setuju berpartisipasi.',
                  ),
                ),
                UiButton(
                  onPressed: busy || !checked ? null : _accept,
                  child: const Text('Konfirmasi persetujuan'),
                ),
              ],
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: busy ? null : _exit,
                child: const Text('Keluar tanpa melanjutkan'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
