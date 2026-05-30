import 'package:flutter/material.dart';
import 'presentation/dashboard_page.dart'; // Yeni oluşturduğumuz sayfayı import ediyoruz

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Akıllı Kampüs Duyuru Sistemi',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.indigo),
        useMaterial3: true,
      ),
      home:
          const DashboardPage(), // Doğrudan presentation katmanındaki sayfayı açıyoruz
    );
  }
}
