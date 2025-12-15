import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';

class SignupScreen extends StatefulWidget {
  const SignupScreen({super.key});

  @override
  State<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends State<SignupScreen> {
  final fullName = TextEditingController();
  final phone = TextEditingController();
  final email = TextEditingController();
  final password = TextEditingController();
  final address = TextEditingController();

  String gender = "male";
  String role = "buyer";
  String errorMessage = "";

  // ... (imports and class structure remain the same)

  Future<void> handleSignup() async {
    // ... (Your initial validation checks remain here)
    if (fullName.text.isEmpty ||
        phone.text.isEmpty ||
        email.text.isEmpty ||
        password.text.isEmpty ||
        address.text.isEmpty) {
      setState(() {
        errorMessage = "Error, Please fill out all fields.";
      });
      return;
    }

    try {
      final cred = await FirebaseAuth.instance.createUserWithEmailAndPassword(
        email: email.text.trim(),
        password: password.text.trim(),
      );

      final uid = cred.user!.uid;

      await FirebaseFirestore.instance.collection("users").doc(uid).set({
        "name": fullName.text.trim(),
        "phone": phone.text.trim(),
        "gender": gender,
        "role": role,
        "email": email.text.trim(),
        "address": address.text.trim(),
      });

      setState(() {
        errorMessage = "Success, Account created!";
      });

      Navigator.pushReplacementNamed(context, "/login");

    } on FirebaseAuthException catch (e) {
      String userMessage;

      // Check for the specific 'email-already-in-use' error code
      if (e.code == 'email-already-in-use') {
        userMessage = "A user with this email already exists. Please log in.";
      } else if (e.code == 'weak-password') {
        userMessage = "The password provided is too weak.";
      } else if (e.code == 'invalid-email') {
        userMessage = "The email address is not valid.";
      } else {
        userMessage = "Signup Failed, ${e.message}";
      }

      setState(() {
        errorMessage = userMessage;
      });
    } catch (e) {
      // Catch any non-Firebase exceptions (less common here but good practice)
      setState(() {
        errorMessage = "An unexpected error occurred: $e";
      });
    }
  }

// ... (rest of the class remains the same)

  Future<void> getCurrentLocation() async {
    try {
      LocationPermission permission = await Geolocator.requestPermission();

      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        setState(() {
          errorMessage = "Permission denied, location required.";
        });
        return;
      }

      Position pos = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );

      List<Placemark> placemark =
      await placemarkFromCoordinates(pos.latitude, pos.longitude);

      if (placemark.isNotEmpty) {
        final p = placemark.first;
        final formatted =
            "${p.name ?? ""}, ${p.street ?? ""}, ${p.locality ?? ""}, ${p.administrativeArea ?? ""}, ${p.postalCode ?? ""}";

        setState(() {
          address.text = formatted;
        });
      }
    } catch (e) {
      setState(() {
        errorMessage = "Location Error, $e";
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xfff6fdf7),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            const SizedBox(height: 40),
            const Text(
              "Dripify",
              style: TextStyle(fontSize: 32, fontWeight: FontWeight.bold, color: Color(0xff00aa55)),
            ),
            const Text(
              "Create your drops account",
              style: TextStyle(fontSize: 16, color: Colors.grey),
            ),
            const SizedBox(height: 30),

            _input(fullName, "Full Name"),
            _input(phone, "Phone Number", keyboard: TextInputType.phone),

            _label("Gender"),
            _options(["male", "female", "other"], gender, (v) {
              setState(() => gender = v);
            }),

            _label("Role"),
            _options(["buyer", "seller"], role, (v) {
              setState(() => role = v);
            }),

            _input(email, "Email", keyboard: TextInputType.emailAddress),
            _input(password, "Password", isPassword: true),

            // Address + Location Button
            Row(
              children: [
                Expanded(
                  child: _input(address, "Address"),
                ),
                const SizedBox(width: 10),
                InkWell(
                  onTap: getCurrentLocation,
                  child: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Color(0xff00aa55),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(Icons.location_on, color: Colors.white),
                  ),
                ),
              ],
            ),

            if (errorMessage.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(
                  errorMessage,
                  style: const TextStyle(color: Colors.red),
                ),
              ),

            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: handleSignup,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xff00aa55),
                padding: const EdgeInsets.symmetric(vertical: 14),
                minimumSize: const Size(double.infinity, 50),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
              child: const Text("Sign Up",
                  style: TextStyle(color: Colors.white, fontSize: 16)),
            ),

            const SizedBox(height: 24),
            TextButton(
              onPressed: () {
                Navigator.pushReplacementNamed(context, "/login");
              },
              child: const Text(
                "Already have an account? Login",
                style: TextStyle(color: Color(0xff00aa55), fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Reusable input
  Widget _input(TextEditingController c, String hint,
      {bool isPassword = false, TextInputType keyboard = TextInputType.text}) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: Colors.grey.shade300),
        borderRadius: BorderRadius.circular(12),
      ),
      child: TextField(
        controller: c,
        obscureText: isPassword,
        keyboardType: keyboard,
        decoration: InputDecoration(
          hintText: hint,
          border: InputBorder.none,
        ),
      ),
    );
  }

  // Label
  Widget _label(String text) {
    return Container(
      alignment: Alignment.centerLeft,
      margin: const EdgeInsets.only(bottom: 6, top: 6),
      child: Text(text, style: const TextStyle(fontWeight: FontWeight.bold)),
    );
  }

  // Options (Gender / Role)
  Widget _options(List<String> items, String selected, Function(String) onTap) {
    return Row(
      children: items.map((item) {
        final active = item == selected;
        return Expanded(
          child: InkWell(
            onTap: () => onTap(item),
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
              padding: const EdgeInsets.symmetric(vertical: 12),
              decoration: BoxDecoration(
                color: active ? const Color(0xff00aa55) : Colors.white,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: active ? const Color(0xff00aa55) : Colors.grey.shade400,
                ),
              ),
              child: Center(
                child: Text(
                  item[0].toUpperCase() + item.substring(1),
                  style: TextStyle(
                    color: active ? Colors.white : Colors.black,
                    fontWeight: active ? FontWeight.bold : FontWeight.normal,
                  ),
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }
}
