import 'package:flutter/material.dart';

import 'app.dart';
import 'features/health/health_repository.dart';

void main() {
  try {
    runApp(HebatApp(repository: HttpHealthRepository.fromEnvironment()));
  } on FormatException {
    runApp(
      const MaterialApp(
        home: Scaffold(
          body: Center(child: Text('Konfigurasi alamat backend tidak valid.')),
        ),
      ),
    );
  }
}
