import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'login.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:intl/intl.dart';

class HomeScreen extends StatefulWidget {
  @override
  _HomeScreenState createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  List<dynamic> pesananBaru = [];
  List<dynamic> pesananDiproses = [];
  List<dynamic> pesananSelesai = [];
  bool isLoading = true;
  Timer? orderPollingTimer;

  @override
  void initState() {
    super.initState();
    fetchOrders();
    // Jalankan polling setiap 5 detik
    orderPollingTimer = Timer.periodic(Duration(seconds: 5), (timer) {
      fetchOrders();
    });
  }

  void logout() async {
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (context) => LoginScreen()),
    );
  }

  @override
  void dispose() {
    orderPollingTimer?.cancel(); // Hentikan polling saat aplikasi ditutup
    super.dispose();
  }

  final AudioPlayer _audioPlayer = AudioPlayer();
  List<dynamic> previousOrders = []; // Simpan jumlah pesanan sebelumnya

  Future<void> fetchOrders() async {
    const String apiUrl = "http://127.0.0.1:8000/pesanan/orders/";
    print("🔄 Fetching orders from $apiUrl...");

    try {
      final response = await http.get(Uri.parse(apiUrl));

      if (response.statusCode == 200) {
        final responseData = jsonDecode(response.body);
        print("📥 Data orders diterima: $responseData");

        if (responseData['success']) {
          List<dynamic> newOrders = responseData['orders']
              .where((order) => order['status_pesanan'] == "Baru")
              .toList();

          List<dynamic> pesananDiprosesList = responseData['orders']
              .where((order) => order['status_pesanan'] == "Diproses")
              .toList();

          List<dynamic> pesananDisajikan = responseData['orders']
              .where((order) => order['status_pesanan'] == "Disajikan")
              .toList();

          // sortir berdasarkan tanggal terbaru
          pesananDisajikan.sort((a, b) => b['idorder'].compareTo(a['idorder']));

          print("🟢 Pesanan Selesai: ${pesananDisajikan.length} pesanan ditemukan");

          // Cek pesanan baru masuk
          if (newOrders.length > previousOrders.length) {
            playNotificationSound(); // Mainkan suara notifikasi
          }

          setState(() {
            pesananBaru = newOrders;
            pesananDiproses = pesananDiprosesList;
            pesananSelesai = pesananDisajikan;
            isLoading = false;
          });

          // Simpan jumlah pesanan sebelumnya
          previousOrders = List.from(newOrders);
        } else {
          throw Exception("Gagal mengambil data orders");
        }
      } else {
        throw Exception("Error HTTP ${response.statusCode}: ${response.body}");
      }
    } catch (error) {
      print("⚠️ Error fetching orders: $error");
      setState(() {
        isLoading = false; // 🔥 Tetap ubah state agar loading tidak terus menerus
      });
    }
  }

  void playNotificationSound() async {
    try {
      await _audioPlayer.play(AssetSource("bells.mp3"));
    } catch (e) {
      print("Error playing sound: $e");
    }
  }

  Future<void> updateOrderStatus(String nomorOrder, String newStatus) async {
    const String updateApiUrl = "http://127.0.0.1:8000/pesanan/update_order/";

    try {
      final response = await http.post(
        Uri.parse(updateApiUrl),
        headers: {"Content-Type": "application/json"},
        body: jsonEncode({"nomor_order": nomorOrder, "status_pesanan": newStatus}),
      );

      if (response.statusCode == 200) {
        final responseData = jsonDecode(response.body);
        if (responseData['success']) {
          // API sukses -> Sinkronkan UI
          setState(() {
            moveOrderToNewStatus(nomorOrder, newStatus);
          });

          // Tunggu 1 detik sebelum memanggil fetchOrders agar perubahan tersimpan di server
          await Future.delayed(Duration(seconds: 1));
          fetchOrders();
        } else {
          print("Gagal memperbarui status di backend: ${responseData['message']}");
        }
      } else {
        print("Gagal memperbarui status: ${response.body}");
      }
    } catch (error) {
      print("Error updating order status: $error");
    }
  }

  void moveOrderToNewStatus(String nomorOrder, String newStatus) {
    setState(() {
      Map<String, dynamic>? updatedOrder;

      if (newStatus == "Diproses") {
        updatedOrder = pesananBaru.firstWhere(
              (order) => order['nomor_order'] == nomorOrder,
          orElse: () => null,
        );

        if (updatedOrder != null) {
          Map<String, dynamic> newOrder = Map<String, dynamic>.from(updatedOrder);
          newOrder['status_pesanan'] = newStatus;

          pesananBaru.removeWhere((order) => order['nomor_order'] == nomorOrder);
          pesananDiproses.add(newOrder);
        }
      } else if (newStatus == "Disajikan") {
        updatedOrder = pesananDiproses.firstWhere(
              (order) => order['nomor_order'] == nomorOrder,
          orElse: () => null,
        );

        if (updatedOrder != null) {
          Map<String, dynamic> newOrder = Map<String, dynamic>.from(updatedOrder);
          newOrder['status_pesanan'] = newStatus;

          pesananDiproses.removeWhere((order) => order['nomor_order'] == nomorOrder);
          pesananSelesai.add(newOrder);

          print("✅ Pesanan $nomorOrder berhasil dipindahkan ke Pesanan Selesai!");
        } else {
          print("⚠️ Gagal menemukan pesanan dengan nomor $nomorOrder di Pesanan Diproses!");
        }
      }
    });
  }

  Widget buildOrderCard(Map<String, dynamic> order) {
    return LayoutBuilder(
        builder: (context, constraints) {
          Color headerColor;
          String buttonText;
          String newStatus;

          if (order['status_pesanan'] == "Baru") {
            headerColor = Colors.red;
            buttonText = "PROCESS";
            newStatus = "Diproses";
          } else if (order['status_pesanan'] == "Diproses") {
            headerColor = Colors.orange;
            buttonText = "READY";
            newStatus = "Disajikan";
          } else {
            headerColor = Colors.green;
            buttonText = "";
            newStatus = "";
          }
          return Card(
            elevation: 4,
            margin: EdgeInsets.symmetric(vertical: 5, horizontal: 8),
            child: Column(
              children: [
                // Header
                Container(
                  color: headerColor,
                  padding: EdgeInsets.all(8),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            "#${order['nomor_order']}",
                            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                          ),
                          Text(
                            order['nama_pelanggan'].toUpperCase(),
                            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                      Divider(color: Colors.white, thickness: 2),
                      Center(
                        child: Text(
                          order['layanan'].toUpperCase(),
                          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ],
                  ),
                ),
                // Daftar Pesanan
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    child: SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: order['pesanan'].map<Widget>((item) {
                          return Text(
                            "${item['jumlah']}x ${item['nama_item']}",
                            style: TextStyle(fontSize: 18),
                          );
                        }).toList(),
                      ),
                    ),
                  ),
                ),
                // Tombol aksi
                if (newStatus.isNotEmpty)
                  Padding(
                    padding: EdgeInsets.all(8),
                    child: SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: buttonText == "READY" ? Colors.green : Colors.orange,
                        ),
                        onPressed: () => updateOrderStatus(order['nomor_order'], newStatus),
                        child: Text(buttonText, style: TextStyle(color: Colors.white)),
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
    );
  }

  Widget buildOrderSection(String title, List<dynamic> orders, Color color) {
    return Expanded(
      child: Container(
        color: color.withOpacity(0.1),
        padding: EdgeInsets.symmetric(vertical: 10),
        child: Column(
          children: [
            Container(
              width: double.infinity,
              padding: EdgeInsets.symmetric(vertical: 10),
              color: color,
              child: Center(
                child: Text(
                  title,
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white),
                ),
              ),
            ),
            Expanded(
              child: orders.isEmpty
                  ? Center(child: Text("Tidak ada pesanan"))
                  : LayoutBuilder(
                builder: (context, constraints) {
                  int crossAxisCount = (constraints.maxWidth ~/ 200).clamp(1, 3);

                  return GridView.builder(
                    padding: EdgeInsets.all(8),
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: crossAxisCount,
                      crossAxisSpacing: 10,
                      mainAxisSpacing: 10,
                      childAspectRatio: 0.8,
                    ),
                    itemCount: orders.length,
                    itemBuilder: (context, index) {
                      return buildOrderCard(orders[index]);
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget summaryCard(String title, int count, Color color) {
    return Container(
      padding: EdgeInsets.symmetric(vertical: 12, horizontal: 20),
      decoration: BoxDecoration(
        color: color.withOpacity(0.9), // Gunakan warna sedikit transparan
        borderRadius: BorderRadius.circular(12), // Tambahkan border radius
        boxShadow: [
          BoxShadow(
            color: Colors.black26,
            blurRadius: 6,
            offset: Offset(0, 3), // Shadow ke bawah agar terlihat 3D
          ),
        ],
      ),
      child: Column(
        children: [
          Text(
            "$count",
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
          SizedBox(height: 5),
          Text(
            title,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[300], // Latar belakang abu-abu terang
      appBar: AppBar(
        title: Text("KDS",
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.white, // AppBar putih agar kontras
        elevation: 2, // Tambahkan shadow agar terlihat lebih modern
        actions: [
          Text("Logout",
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            textAlign: TextAlign.center,
          ),
          IconButton(
            icon: Icon(Icons.logout, color: Colors.black87), // Sesuaikan warna ikon
            onPressed: logout,
          ),
        ],
      ),
      body: isLoading
          ? Center(child: CircularProgressIndicator())
          : Column(
        children: [
          Padding(
            padding: const EdgeInsets.only(right: 20),
            child: Image.asset("images/logo.png", width: 80), // Tambahkan logo
          ),
          Text("Kitchen Display System Kopi Shinta",
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
            textAlign: TextAlign.center,
          ),
          // 🔹 Waktu Saat Ini
          Padding(
            padding: EdgeInsets.all(10),
            child: Text(
              "${DateFormat('EEEE, dd MMMM yyyy HH:mm:ss').format(DateTime.now())}",
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
          ),
          // 🔹 Ringkasan Total Pesanan
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                summaryCard("Pesanan Baru", pesananBaru.length, Colors.red),
                summaryCard("Pesanan Diproses", pesananDiproses.length, Colors.orange),
                summaryCard("Pesanan Selesai", pesananSelesai.length, Colors.green),
              ],
            ),
          ),
          SizedBox(height: 10),
          Divider(color: Colors.black54, thickness: 5),
          Divider(color: Colors.black54, thickness: 10),
          // 🔹 Grid Pesanan
          Expanded(
            child: Row(
              children: [
                buildOrderSection("Pesanan Baru", pesananBaru, Colors.red),
                buildOrderSection("Pesanan Diproses", pesananDiproses, Colors.orange),
                buildOrderSection("Pesanan Selesai", pesananSelesai, Colors.green),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
