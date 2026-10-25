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
                  'Status koneksi',
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                const SizedBox(height: 12),
                const Text(
                  'Fondasi prototipe penelitian. '
                  'Pencatatan transaksi belum tersedia pada versi ini.',
                ),
                const SizedBox(height: 24),
                FutureBuilder<HealthSnapshot>(
                  future: _check,
                  builder: (context, state) {
                    final loading =
                        state.connectionState != ConnectionState.done;
                    final health = state.data;
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (loading) ...[
                          const Center(
                            child: CircularProgressIndicator(
                              semanticsLabel: 'Memeriksa koneksi backend',
                            ),
                          ),
                          const SizedBox(height: 16),
                          const Text('Memeriksa koneksi backend…'),
                        ] else if (state.hasError) ...[
                          const Icon(Icons.cloud_off, size: 48),
                          const SizedBox(height: 16),
                          Text(switch (state.error) {
                            HealthFailure.offline =>
                              'Tidak terhubung. Periksa koneksi dan alamat backend.',
                            HealthFailure.timeout =>
                              'Backend belum merespons. Coba lagi.',
                            HealthFailure.invalid =>
                              'Respons backend tidak dapat dibaca. Coba lagi.',
                            _ => 'Layanan sementara tidak tersedia. Coba lagi.',
                          }),
                        ] else if (health != null) ...[
                          Icon(
                            health.ready
                                ? Icons.check_circle
                                : Icons.warning_amber,
                            size: 48,
                            color: health.ready
                                ? Theme.of(context).colorScheme.primary
                                : Theme.of(context).colorScheme.error,
                          ),
                          const SizedBox(height: 16),
                          Text(
                            health.ready
                                ? 'Backend siap digunakan'
                                : 'Backend belum siap',
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          const SizedBox(height: 12),
                          Text('Database: ${_status(health.postgres)}'),
                          Text('Antrean/cache: ${_status(health.redis)}'),
                        ],
                        const SizedBox(height: 24),
                        FilledButton.icon(
                          onPressed: loading ? null : _retry,
                          icon: const Icon(Icons.refresh),
                          label: const Text('Coba lagi'),
                        ),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );

  String _status(DependencyStatus value) =>
      value == DependencyStatus.up ? 'Terhubung' : 'Tidak tersedia';
}
