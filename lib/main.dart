import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'providers/absensi_provider.dart';
import 'providers/kelas_provider.dart';
import 'screens/kelas_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const AbsenKelasApp());
}

class AbsenKelasApp extends StatelessWidget {
  const AbsenKelasApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => KelasProvider()),
        ChangeNotifierProvider(create: (_) => AbsensiProvider()),
      ],
      child: MaterialApp(
        title: 'Absen Kelas',
        debugShowCheckedModeBanner: false,
        themeMode: ThemeMode.system,
        theme: ThemeData(
          useMaterial3: true,
          colorScheme: ColorScheme.fromSeed(
            seedColor: Colors.indigo,
            brightness: Brightness.light,
          ),
        ),
        darkTheme: ThemeData(
          useMaterial3: true,
          colorScheme: ColorScheme.fromSeed(
            seedColor: Colors.indigo,
            brightness: Brightness.dark,
          ),
        ),
        home: const KelasScreen(),
      ),
    );
  }
}
