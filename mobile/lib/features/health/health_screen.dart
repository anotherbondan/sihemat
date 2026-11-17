import '../../ui/interaction.dart';
import '../../ui/panels.dart';
import 'package:flutter/material.dart';

import 'health_repository.dart';

class HealthScreen extends StatefulWidget {
  const HealthScreen({super.key, required this.repository});

  final HealthRepository repository;

  @override
  State<HealthScreen> createState() => _HealthScreenState();
}

class _HealthScreenState extends State<HealthScreen> {
  late Future<HealthSnapshot> _check;

  @override
  void initState() {
    super.initState();
    _check = widget.repository.check();
  }

  void _retry() {
    final nextCheck = widget.repository.check();
    setState(() {
      _check = nextCheck;
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Koneksi layanan'),
      flexibleSpace: const UiHeaderBackdrop(),
    ),
    body: UiPageBody(
      child: Align(
        alignment: Alignment.topCenter,
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(24, 28, 24, bottomSpacing(context)),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: FutureBuilder<HealthSnapshot>(
              future: _check,
              builder: (context, state) {
                final loading = state.connectionState != ConnectionState.done;
                final health = state.data;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (loading) const UiSkeleton(),
                    UiPanel(
                      title: loading
                          ? 'Memeriksa koneksi backend…'
                          : health?.ready == true
                          ? 'Backend siap digunakan'
                          : 'Backend belum siap',
                      icon: loading
                          ? Icons.sync
                          : health?.ready == true
                          ? Icons.cloud_done_outlined
                          : Icons.cloud_off_outlined,
                      children: [
                        const Text(
                          'Status koneksi aplikasi ke server. Ketersediaan layanan AI diperiksa terpisah.',
                        ),
                      ],
                    ),
                    UiPanel(
                      title: 'Status layanan',
                      children: [
                        _statusRow(
                          'Database',
                          loading
                              ? null
                              : health?.postgres ?? DependencyStatus.down,
                        ),
                        _statusRow(
                          'Redis / cache',
                          loading
                              ? null
                              : health?.redis ?? DependencyStatus.down,
                        ),
                      ],
                    ),
                    if (state.hasError)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: Text(
                          switch (state.error) {
                            HealthFailure.offline =>
                              'Tidak terhubung. Periksa koneksi dan alamat backend.',
                            HealthFailure.timeout =>
                              'Backend belum merespons. Coba lagi.',
                            HealthFailure.invalid =>
                              'Respons backend tidak dapat dibaca. Coba lagi.',
                            _ => 'Layanan sementara tidak tersedia. Coba lagi.',
                          },
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                      ),
                    UiButton(
                      onPressed: loading ? null : _retry,
                      child: const Text('Coba lagi'),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    ),
  );

  Widget _statusRow(String label, DependencyStatus? status) => Row(
    children: [
      Icon(
        status == DependencyStatus.up
            ? Icons.check_circle_outline
            : status == null
            ? Icons.more_horiz
            : Icons.error_outline,
        color: status == DependencyStatus.down
            ? Theme.of(context).colorScheme.error
            : Theme.of(context).colorScheme.onSurfaceVariant,
        size: 20,
      ),
      const SizedBox(width: 12),
      Expanded(
        child: Text(
          '$label: ${status == null
              ? 'Memeriksa…'
              : status == DependencyStatus.up
              ? 'Terhubung'
              : 'Tidak tersedia'}',
        ),
      ),
    ],
  );
}
