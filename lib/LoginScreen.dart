import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final email = TextEditingController();
  final password = TextEditingController();
  bool secure = true;
  String errorMessage = "";

  Future<void> handleLogin() async {
    try {
      final cred = await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: email.text.trim(),
        password: password.text.trim(),
      );

      final uid = cred.user!.uid;

      final doc =
      await FirebaseFirestore.instance.collection("users").doc(uid).get();

      if (!doc.exists) {
        setState(() {
          errorMessage = "Error, User profile not found.";
        });
        return;
      }

      final data = doc.data()!;
      final role = data["role"];

      if (role == "buyer") {
        Navigator.pushReplacementNamed(context, "/buyer");
      } else if (role == "seller") {
        Navigator.pushReplacementNamed(context, "/seller");
      } else {
        setState(() {
          errorMessage = "Error, Invalid role.";
        });
      }
    } catch (e) {
      setState(() {
        errorMessage = "Login failed, $e";
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xfff6fdf7),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // ---------------------------------------------------
            // CHANGED: Use CircleAvatar to make the image circular
            // ---------------------------------------------------
            const CircleAvatar(
              radius: 60, // Radius 60 creates a 120x120 circle
              backgroundColor: Colors.transparent, // Prevents background color if image is a transparent PNG
              backgroundImage: AssetImage('assets/icon.png'),
            ),
            // ---------------------------------------------------

            const SizedBox(height: 16),
            const Text("Welcome to Dripify",
                style: TextStyle(fontSize: 16, color: Colors.grey)),

            const SizedBox(height: 20),

            _input(email, "Email"),

            _passwordInput(),

            if (errorMessage.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(errorMessage,
                    style: const TextStyle(color: Colors.red)),
              ),

            const SizedBox(height: 20),

            ElevatedButton(
              onPressed: handleLogin,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xff00aa55),
                minimumSize: const Size(double.infinity, 50),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
              child: const Text("Sign In",
                  style: TextStyle(color: Colors.white, fontSize: 16)),
            ),

            const SizedBox(height: 20),

            TextButton(
              onPressed: () {
                Navigator.pushReplacementNamed(context, "/signup");
              },
              child: const Text(
                "Don't have an account? Signup",
                style: TextStyle(color: Color(0xff00aa55), fontWeight: FontWeight.bold),
              ),
            )
          ],
        ),
      ),
    );
  }

  Widget _input(TextEditingController c, String hint) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: TextField(
        controller: c,
        decoration: InputDecoration(hintText: hint, border: InputBorder.none),
      ),
    );
  }

  Widget _passwordInput() {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: password,
              obscureText: secure,
              decoration: const InputDecoration(
                hintText: "Password",
                border: InputBorder.none,
              ),
            ),
          ),
          IconButton(
            icon: Icon(secure ? Icons.visibility_off : Icons.visibility,
                color: Colors.grey),
            onPressed: () {
              setState(() => secure = !secure);
            },
          )
        ],
      ),
    );
  }
}