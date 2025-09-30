import 'package:face_sdk/face_sdk.dart';
import 'package:flutter/material.dart';

import 'screens/home_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  String? initError;
  try {
    await FaceSdk.initialize(
      const FaceSdkConfig(
        serialNumber:
            'KMF-BWS-2CF13E05-B185-4AC8-9900-BA079CE86919', // wajib diisi
        livenessThreshold: 0.90, // skor minimal agar dianggap asli (0.0 - 1.0)
        matchThreshold: 0.80, // kemiripan minimal agar dianggap cocok
        livenessWindowSize: 5, // jumlah frame untuk rata-rata skor
        debug:
            true, // lihat log '[FaceSdk] liveness raw=...' + potongan wajah di layar liveness
      ),
    );
  } on FaceSdkException catch (e) {
    // Serial number kosong/salah atau model gagal dimuat: aplikasi tidak bisa dipakai.
    initError = e.message ?? e.code.name;
  }

  runApp(MyApp(initError: initError));
}

class MyApp extends StatelessWidget {
  const MyApp({super.key, this.initError});

  final String? initError;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Face SDK Demo',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: Colors.indigo, useMaterial3: true),
      darkTheme: ThemeData(
          colorSchemeSeed: Colors.indigo,
          brightness: Brightness.dark,
          useMaterial3: true),
      themeMode: ThemeMode.system,
      home: initError == null
          ? const HomeScreen()
          : Scaffold(
              body: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    'Inisialisasi Face SDK gagal:\n$initError',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Colors.red),
                  ),
                ),
              ),
            ),
    );
  }
}
