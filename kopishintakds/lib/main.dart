import 'package:flutter/material.dart';
import 'screens/login.dart'; // Import file login.dart

void main() {
  runApp(MyApp());
}

class MyApp extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Kopi Shinta KDS',
      theme: ThemeData(primarySwatch: Colors.brown),
      home: LoginScreen(), // Halaman awal adalah Login
    );
  }
}
