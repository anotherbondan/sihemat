import 'package:flutter/material.dart';

import 'features/health/health_repository.dart';
import 'features/health/health_screen.dart';

class HebatApp extends StatefulWidget {
  const HebatApp({super.key, required this.repository});

  final HealthRepository repository;

  @override
  State<HebatApp> createState() => _HebatAppState();
}

class _HebatAppState extends State<HebatApp> {
  @override
  void dispose() {
    widget.repository.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'HEBAT',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF176B5B)),
      useMaterial3: true,
    ),
    home: HealthScreen(repository: widget.repository),
  );
}
