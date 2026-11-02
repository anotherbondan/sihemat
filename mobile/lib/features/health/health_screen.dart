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
                borderRadius: BorderRadius.circular(2),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x16000000),
                    blurRadius: 8,
                    offset: Offset(0, 2),
                  ),
                ],
              ),
              child: FutureBuilder<HealthSnapshot>(
                future: _check,
                builder: (context, state) {
                  final loading = state.connectionState != ConnectionState.done;
                  final health = state.data;
                  final postgres = loading
                      ? null
                      : health?.postgres ?? DependencyStatus.down;
                  final redis = loading
                      ? null
                      : health?.redis ?? DependencyStatus.down;
                  return Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SizedBox(height: 220),
                      const Text(
                        'HEBAT',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Color(0xFF6E1D2D),
                          fontSize: 30,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.5,
                        ),
                      ),
                      const SizedBox(height: 18),
                      Text(
                        loading
                            ? 'Memeriksa koneksi backend'
                            : health?.ready == true
                            ? 'Backend siap digunakan'
                            : 'Backend belum sepenuhnya siap',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Color(0xFF765E5B),
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFBF7F1),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: const Color(0xFFDCCFC0)),
                        ),
                        child: Column(
                          children: [
                            _statusRow(
                              'PostgreSQL',
                              postgres,
                              loading: loading,
                            ),
                            const Divider(color: Color(0xFFDCCFC0)),
                            _statusRow(
                              'Redis / cache',
                              redis,
                              loading: loading,
                            ),
                          ],
                        ),
                      ),
                      if (!loading && health != null && !health.ready) ...[
                        const SizedBox(height: 14),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFDEDC),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Text(
                            redis == DependencyStatus.down
                                ? 'Cache belum tersedia. Data tetap bisa dimuat, tetapi lebih lambat.'
                                : 'Backend belum siap. Periksa layanan yang gagal lalu coba lagi.',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Color(0xFFB12720),
                              fontSize: 15,
                              height: 1.35,
                            ),
                          ),
                        ),
                      ],
                      if (state.hasError) ...[
                        const SizedBox(height: 14),
                        Text(
                          switch (state.error) {
                            HealthFailure.offline =>
                              'Tidak terhubung. Periksa koneksi dan alamat backend.',
                            HealthFailure.timeout =>
                              'Backend belum merespons. Coba lagi.',
                            HealthFailure.invalid =>
                              'Respons backend tidak dapat dibaca. Coba lagi.',
                            _ => 'Layanan sementara tidak tersedia. Coba lagi.',
                          },
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Color(0xFFB12720)),
                        ),
                      ],
                      const SizedBox(height: 14),
                      FilledButton(
                        onPressed: loading ? null : _retry,
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF6E1D2D),
                          minimumSize: const Size.fromHeight(50),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: const Text('Coba lagi'),
                      ),
                      const SizedBox(height: 220),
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

  Widget _statusRow(
    String label,
    DependencyStatus? status, {
    required bool loading,
  }) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: const TextStyle(fontSize: 17, color: Color(0xFF241318)),
          ),
        ),
        Text(
          loading ? 'Memeriksa…' : _status(status!),
          style: TextStyle(
            color: loading
                ? const Color(0xFF765E5B)
                : status == DependencyStatus.up
                ? const Color(0xFF216B54)
                : const Color(0xFFB12720),
            fontSize: 17,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    ),
  );

  String _status(DependencyStatus value) =>
      value == DependencyStatus.up ? 'Terhubung' : 'Tidak tersedia';
}
