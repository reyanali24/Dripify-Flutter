import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fl_chart/fl_chart.dart';

class SellerProfileScreen extends StatefulWidget {
  const SellerProfileScreen({super.key});

  @override
  State<SellerProfileScreen> createState() => _SellerProfileScreenState();
}

class _SellerProfileScreenState extends State<SellerProfileScreen> {
  // State
  Map<String, dynamic>? _profile;
  List<Map<String, dynamic>> _orders = [];
  bool _isLoading = true;
  String? _errorMessage;

  // Edit Modal state
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _genderController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _fetchData();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _genderController.dispose();
    super.dispose();
  }

  // Handle Logout
  Future<void> _handleLogout() async {
    try {
      await FirebaseAuth.instance.signOut();
      if (mounted) {
        Navigator.of(context).pushNamedAndRemoveUntil(
          '/login',
              (Route<dynamic> route) => false,
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = "Logout Failed: $e";
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Logout Failed: $e")),
        );
      }
    }
  }

  // Fetch Profile and Orders Data
  Future<void> _fetchData() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;

    if (uid == null) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _errorMessage = "Error: No authenticated user.";
        });
      }
      return;
    }

    try {
      // 1. Fetch User Profile
      final userSnap =
      await FirebaseFirestore.instance.collection('users').doc(uid).get();
      if (userSnap.exists) {
        _profile = userSnap.data();
      }

      // 2. Fetch Orders
      final orderQuery = await FirebaseFirestore.instance
          .collection('orders')
          .where('sellerId', isEqualTo: uid)
          .get();

      _orders = orderQuery.docs
          .map((doc) => doc.data() as Map<String, dynamic>)
          .toList();
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = "Failed to load profile or orders: ${e.toString()}";
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  // Handle Save Changes
  Future<void> _handleSave() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    try {
      await FirebaseFirestore.instance.collection('users').doc(uid).update({
        'name': _nameController.text.trim(),
        'phone': _phoneController.text.trim(),
        'gender': _genderController.text.trim(),
      });
      if (mounted) {
        setState(() {
          _profile = {
            ..._profile!,
            'name': _nameController.text.trim(),
            'phone': _phoneController.text.trim(),
            'gender': _genderController.text.trim(),
          };
        });
        Navigator.of(context).pop(); // Close the modal
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Update Failed: $e")),
        );
      }
    }
  }

  // Open Edit Modal (Dialog in Flutter)
  void _openEditModal() {
    if (_profile == null) return;

    _nameController.text = _profile!['name'] ?? '';
    _phoneController.text = _profile!['phone'] ?? '';
    _genderController.text = _profile!['gender'] ?? '';

    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Edit Profile'),
          content: SingleChildScrollView(
            child: ListBody(
              children: <Widget>[
                TextField(
                  controller: _nameController,
                  decoration: const InputDecoration(labelText: 'Name'),
                ),
                TextField(
                  controller: _phoneController,
                  decoration: const InputDecoration(labelText: 'Phone'),
                  keyboardType: TextInputType.phone,
                ),
                TextField(
                  controller: _genderController,
                  decoration: const InputDecoration(labelText: 'Gender'),
                ),
              ],
            ),
          ),
          actions: <Widget>[
            TextButton(
              child: const Text('Cancel', style: TextStyle(color: Colors.grey)),
              onPressed: () {
                Navigator.of(context).pop();
              },
            ),
            ElevatedButton(
              onPressed: _handleSave,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xff00aa55),
              ),
              child: const Text('Save', style: TextStyle(color: Colors.white)),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircularProgressIndicator(color: Color(0xff00aa55)),
              Padding(
                padding: EdgeInsets.only(top: 8.0),
                child: Text('Loading profile...'),
              ),
            ],
          ),
        ),
      );
    }

    if (_profile == null) {
      return Scaffold(
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(_errorMessage ?? 'Profile data unavailable.',
                  style: const TextStyle(color: Colors.red)),
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: _handleLogout,
                child: const Text('Logout'),
              ),
            ],
          ),
        ),
      );
    }

    // Calculate Order Stats
    final int ordersReceived = _orders.length;
    final int ordersCompleted =
        _orders.where((o) => o['status'] == 'completed').length;
    final int ordersCancelled =
        _orders.where((o) => o['status'] == 'cancelled').length;

    // Extracting first letter for avatar
    final String initial =
    (_profile!['name']?.isNotEmpty == true ? _profile!['name'][0] : '?')
        .toUpperCase();
    final String email = FirebaseAuth.instance.currentUser?.email ?? 'N/A';

    return Scaffold(
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            // 1. Logout Button
            Align(
              alignment: Alignment.topRight,
              child: TextButton(
                onPressed: _handleLogout,
                child: const Text('Logout',
                    style: TextStyle(
                        color: Color(0xff00b05b), fontWeight: FontWeight.bold)),
              ),
            ),

            // 2. Profile Heading
            const Padding(
              padding: EdgeInsets.only(bottom: 20.0),
              child: Text(
                'Seller Profile',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w700,
                  color: Color(0xff333333),
                ),
              ),
            ),

            // Avatar
            Center(
              child: Container(
                width: 100,
                height: 100,
                margin: const EdgeInsets.only(bottom: 16),
                decoration: const BoxDecoration(
                  color: Color(0xff00b05b),
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: Text(
                    initial,
                    style: const TextStyle(
                        fontSize: 40,
                        color: Colors.white,
                        fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ),

            // Info Card
            Card(
              elevation: 3,
              margin: const EdgeInsets.only(bottom: 16),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Align(
                      alignment: Alignment.topRight,
                      child: IconButton(
                        icon: const Icon(Icons.edit,
                            color: Color(0xff00b05b), size: 30),
                        onPressed: _openEditModal,
                      ),
                    ),
                    Text('Name: ${_profile!['name'] ?? 'N/A'}',
                        style: const TextStyle(
                            fontSize: 16, color: Color(0xff555555))),
                    const SizedBox(height: 8),
                    Text('Email: $email',
                        style: const TextStyle(
                            fontSize: 16, color: Color(0xff555555))),
                    const SizedBox(height: 8),
                    Text('Phone: ${_profile!['phone'] ?? 'N/A'}',
                        style: const TextStyle(
                            fontSize: 16, color: Color(0xff555555))),
                    const SizedBox(height: 8),
                    Text('Gender: ${_profile!['gender'] ?? 'N/A'}',
                        style: const TextStyle(
                            fontSize: 16, color: Color(0xff555555))),
                    const SizedBox(height: 8),
                    Text('Role: ${_profile!['role'] ?? 'N/A'}',
                        style: const TextStyle(
                            fontSize: 16, color: Color(0xff555555))),
                  ],
                ),
              ),
            ),

            // Order Stats Header
            const Padding(
              padding: EdgeInsets.only(top: 30.0, bottom: 8.0),
              child: Text(
                'Order Stats',
                style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                    color: Color(0xff00aa55)),
              ),
            ),

            // Order Stats Card
            Card(
              elevation: 1,
              color: const Color(0xffe9f7ef),
              margin: const EdgeInsets.only(bottom: 16),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Orders Received: $ordersReceived',
                        style: const TextStyle(
                            fontSize: 16, color: Color(0xff333333))),
                    const SizedBox(height: 6),
                    Text('Completed: $ordersCompleted',
                        style: const TextStyle(
                            fontSize: 16, color: Color(0xff333333))),
                    const SizedBox(height: 6),
                    Text('Cancelled: $ordersCancelled',
                        style: const TextStyle(
                            fontSize: 16, color: Color(0xff333333))),
                  ],
                ),
              ),
            ),

            // Chart Title
            const Padding(
              padding: EdgeInsets.only(top: 8.0, bottom: 8.0),
              child: Text(
                'Order Overview',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: Color(0xff444444),
                ),
              ),
            ),

            // -------------------------------------------------------------
            // REAL CHART IMPLEMENTATION (FIXED PROPERTY NAME)
            // -------------------------------------------------------------
            Container(
              height: 250,
              padding: const EdgeInsets.fromLTRB(16, 24, 16, 10),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.grey.shade200),
                boxShadow: [
                  BoxShadow(
                    color: Colors.grey.withOpacity(0.1),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: BarChart(
                BarChartData(
                  alignment: BarChartAlignment.spaceAround,
                  maxY: (ordersReceived > 0 ? ordersReceived.toDouble() : 10) *
                      1.2,
                  barTouchData: BarTouchData(
                    enabled: true,
                    touchTooltipData: BarTouchTooltipData(
                      // FIXED: Changed getTooltipColor to tooltipBgColor
                      tooltipBgColor: Colors.blueGrey,
                      getTooltipItem: (group, groupIndex, rod, rodIndex) {
                        String status;
                        switch (group.x) {
                          case 0:
                            status = 'Total';
                            break;
                          case 1:
                            status = 'Done';
                            break;
                          case 2:
                            status = 'Cancel';
                            break;
                          default:
                            status = '';
                        }
                        return BarTooltipItem(
                          '$status\n',
                          const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                          ),
                          children: <TextSpan>[
                            TextSpan(
                              text: (rod.toY - 0).toInt().toString(),
                              style: const TextStyle(
                                color: Colors.yellow,
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                  titlesData: FlTitlesData(
                    show: true,
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        getTitlesWidget: (double value, TitleMeta meta) {
                          const style = TextStyle(
                            color: Color(0xff7589a2),
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          );
                          Widget text;
                          switch (value.toInt()) {
                            case 0:
                              text = const Text('Total', style: style);
                              break;
                            case 1:
                              text = const Text('Done', style: style);
                              break;
                            case 2:
                              text = const Text('Cancel', style: style);
                              break;
                            default:
                              text = const Text('', style: style);
                              break;
                          }
                          return SideTitleWidget(
                            axisSide: meta.axisSide,
                            space: 4,
                            child: text,
                          );
                        },
                      ),
                    ),
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    topTitles: AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    rightTitles: AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                  ),
                  gridData: FlGridData(
                    show: true,
                    drawVerticalLine: false,
                    horizontalInterval: 1,
                    getDrawingHorizontalLine: (value) {
                      return FlLine(
                        color: Colors.grey.withOpacity(0.1),
                        strokeWidth: 1,
                      );
                    },
                  ),
                  borderData: FlBorderData(show: false),
                  barGroups: [
                    // Total (Blue)
                    BarChartGroupData(
                      x: 0,
                      barRods: [
                        BarChartRodData(
                          toY: ordersReceived.toDouble(),
                          color: Colors.blueAccent,
                          width: 20,
                          borderRadius: const BorderRadius.only(
                            topLeft: Radius.circular(6),
                            topRight: Radius.circular(6),
                          ),
                        ),
                      ],
                    ),
                    // Completed (Green)
                    BarChartGroupData(
                      x: 1,
                      barRods: [
                        BarChartRodData(
                          toY: ordersCompleted.toDouble(),
                          color: const Color(0xff00aa55),
                          width: 20,
                          borderRadius: const BorderRadius.only(
                            topLeft: Radius.circular(6),
                            topRight: Radius.circular(6),
                          ),
                        ),
                      ],
                    ),
                    // Cancelled (Red)
                    BarChartGroupData(
                      x: 2,
                      barRods: [
                        BarChartRodData(
                          toY: ordersCancelled.toDouble(),
                          color: Colors.redAccent,
                          width: 20,
                          borderRadius: const BorderRadius.only(
                            topLeft: Radius.circular(6),
                            topRight: Radius.circular(6),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            // -------------------------------------------------------------

            if (_errorMessage != null)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(_errorMessage!,
                    style: const TextStyle(color: Colors.red, fontSize: 16)),
              ),

            const SizedBox(height: 24),

            // Logout Button (Bottom)
            ElevatedButton(
              onPressed: _handleLogout,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xff00b05b),
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
              child: const Text(
                'Logout',
                style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 16),
              ),
            ),
            const SizedBox(height: 50),
          ],
        ),
      ),
    );
  }
}