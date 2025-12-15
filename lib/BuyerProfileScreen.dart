import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class BuyerProfileScreen extends StatefulWidget {
  const BuyerProfileScreen({super.key});

  @override
  State<BuyerProfileScreen> createState() => _BuyerProfileScreenState();
}

class _BuyerProfileScreenState extends State<BuyerProfileScreen> {
  // Profile state
  Map<String, dynamic>? _profile;
  bool _isLoading = true;
  String? _errorMessage;

  // Edit Modal state
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _genderController = TextEditingController();
  // 🚩 NEW: Controller for Address
  final TextEditingController _addressController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _fetchProfile();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _genderController.dispose();
    // 🚩 NEW: Dispose Address Controller
    _addressController.dispose();
    super.dispose();
  }

  // Handle Logout (Remains the same)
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
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Logout Failed: $e")),
      );
    }
  }

  // Fetch Profile Data (Remains the same)
  Future<void> _fetchProfile() async {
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
      final docSnapshot =
      await FirebaseFirestore.instance.collection('users').doc(uid).get();
      if (mounted) {
        setState(() {
          if (docSnapshot.exists) {
            _profile = docSnapshot.data();
          } else {
            _errorMessage = "Error: User profile not found.";
          }
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = "Error loading profile: $e";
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
        // 🚩 NEW: Update Address Field
        'address': _addressController.text.trim(),
      });
      if (mounted) {
        setState(() {
          _profile = {
            ..._profile!,
            'name': _nameController.text.trim(),
            'phone': _phoneController.text.trim(),
            'gender': _genderController.text.trim(),
            // 🚩 NEW: Update Address in local state
            'address': _addressController.text.trim(),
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
    // 🚩 NEW: Initialize Address Controller
    _addressController.text = _profile!['address'] ?? '';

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
                // 🚩 NEW: Address Input Field
                TextField(
                  controller: _addressController,
                  decoration: const InputDecoration(labelText: 'Address'),
                  maxLines: 2,
                  keyboardType: TextInputType.streetAddress,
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

  // NEW: Handle Delete Account
  Future<void> _handleDeleteAccount() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Error: No user logged in.")),
        );
      }
      return;
    }
    final uid = user.uid;

    try {
      // 1. Delete user data from Firestore
      await FirebaseFirestore.instance.collection('users').doc(uid).delete();

      // 2. Delete the user authentication record
      await user.delete();

      // Navigate to login screen after successful deletion
      if (mounted) {
        // Close modal first
        Navigator.of(context).pop();

        // Navigate to login, clearing stack
        Navigator.of(context).pushNamedAndRemoveUntil(
          '/login',
              (Route<dynamic> route) => false,
        );
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Account successfully deleted.")),
        );
      }
    } on FirebaseAuthException catch (e) {
      if (e.code == 'requires-recent-login') {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text("Re-authentication required before deleting account.")),
          );
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text("Deletion Failed: ${e.message}")),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("An error occurred during deletion: ${e.toString()}")),
        );
      }
    }
  }

  // NEW: Open Delete Confirmation Modal
  void _openDeleteConfirmationModal() {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Confirm Account Deletion'),
          content: const Text(
            'Are you sure you want to delete your account? This action is permanent and cannot be undone.',
          ),
          actions: <Widget>[
            TextButton(
              child: const Text('Cancel', style: TextStyle(color: Colors.grey)),
              onPressed: () {
                Navigator.of(context).pop();
              },
            ),
            ElevatedButton(
              onPressed: _handleDeleteAccount,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red, // Use red for destructive action
              ),
              child: const Text('Delete Account', style: TextStyle(color: Colors.white)),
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

            // 2. Profile Heading
            const Padding(
              padding: EdgeInsets.only(bottom: 20.0, top: 20.0),
              child: Text(
                'Profile',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w700,
                  color: Color(0xff333333),
                ),
              ),
            ),
            // -------------------------------------------------------------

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

            // Info Card (Contains Edit Icon)
            Card(
              elevation: 3,
              margin: const EdgeInsets.only(bottom: 16),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Align(
                      alignment: Alignment.topRight,
                      child: IconButton(
                        icon: const Icon(Icons.edit, color: Color(0xff00b05b), size: 30),
                        onPressed: _openEditModal,
                      ),
                    ),
                    Text('Name: ${_profile!['name'] ?? 'N/A'}', style: const TextStyle(fontSize: 16, color: Color(0xff555555))),
                    const SizedBox(height: 8),
                    Text('Email: $email', style: const TextStyle(fontSize: 16, color: Color(0xff555555))),
                    const SizedBox(height: 8),
                    Text('Phone: ${_profile!['phone'] ?? 'N/A'}', style: const TextStyle(fontSize: 16, color: Color(0xff555555))),
                    const SizedBox(height: 8),
                    Text('Gender: ${_profile!['gender'] ?? 'N/A'}', style: const TextStyle(fontSize: 16, color: Color(0xff555555))),
                    const SizedBox(height: 8),
                    // 🚩 NEW: Display Address
                    Text('Address: ${_profile!['address'] ?? 'N/A'}', style: const TextStyle(fontSize: 16, color: Color(0xff555555))),
                    const SizedBox(height: 8),
                    Text('Role: ${_profile!['role'] ?? 'N/A'}', style: const TextStyle(fontSize: 16, color: Color(0xff555555))),
                  ],
                ),
              ),
            ),

            // Error message display
            if (_errorMessage != null)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(_errorMessage!,
                    style: const TextStyle(color: Colors.red, fontSize: 16)),
              ),

            const SizedBox(height: 20),

            // DELETE ACCOUNT BUTTON
            ElevatedButton(
              onPressed: _openDeleteConfirmationModal,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red, // Distinct red color for Delete
                padding: const EdgeInsets.symmetric(vertical: 16),
                minimumSize: const Size(double.infinity, 50),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
              child: const Text(
                "Delete Account",
                style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 16),
              ),
            ),

            const SizedBox(height: 10), // Small spacer

            // Logout Button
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
                style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 16),
              ),
            ),
          ],
        ),
      ),
    );
  }
}