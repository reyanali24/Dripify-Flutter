// import 'dart:async';
// import 'package:flutter/material.dart';
// import 'package:cloud_firestore/cloud_firestore.dart';
// import 'package:firebase_auth/firebase_auth.dart';
//
// final FirebaseAuth _auth = FirebaseAuth.instance;
// final FirebaseFirestore _db = FirebaseFirestore.instance;
//
// // --- Data Model ---
// class Comment {
//   final String id;
//   final String? userId;
//   final String userName;
//   final String text;
//   final Timestamp? createdAt;
//
//   Comment.fromMap(Map<String, dynamic> map, this.id)
//       : userId = map['userId'],
//         userName = map['userName'] ?? 'Anonymous',
//         text = map['text'] ?? '',
//         createdAt = map['createdAt'] as Timestamp?;
// }
//
// // --- Main Screen ---
//
// class CommentsScreen extends StatefulWidget {
//   // Argument passed from ProductDetailsScreen (or similar)
//   final String productId;
//
//   const CommentsScreen({super.key, required this.productId});
//
//   // Helper function to extract arguments from named routes
//   static String extractProductId(BuildContext context) {
//     final args = ModalRoute.of(context)?.settings.arguments;
//     if (args is Map<String, dynamic> && args.containsKey('productId')) {
//       return args['productId'] as String;
//     }
//     throw Exception('Product ID not found in arguments.');
//   }
//
//   @override
//   State<CommentsScreen> createState() => _CommentsScreenState();
// }
//
// class _CommentsScreenState extends State<CommentsScreen> {
//   final TextEditingController _textController = TextEditingController();
//   bool _isSubmitting = false;
//
//   @override
//   void dispose() {
//     _textController.dispose();
//     super.dispose();
//   }
//
//   // --- Comment Actions ---
//
//   Future<void> _handlePost() async {
//     final user = _auth.currentUser;
//     if (user == null) {
//       ScaffoldMessenger.of(context).showSnackBar(
//         const SnackBar(content: Text('You must be logged in to comment.')),
//       );
//       return;
//     }
//
//     final trimmedText = _textController.text.trim();
//     if (trimmedText.isEmpty) return;
//
//     if (mounted) setState(() => _isSubmitting = true);
//     try {
//       await _db.collection('products').doc(widget.productId).collection('comments').add({
//         'userId': user.uid,
//         // Fallback for displayName if null (common when using email/password sign-up)
//         'userName': user.displayName ?? user.email ?? 'User',
//         'text': trimmedText,
//         'createdAt': FieldValue.serverTimestamp(),
//         'deleted': false, // Following RN code, though usually deleted items are removed via rule
//       });
//       if (mounted) {
//         _textController.clear();
//       }
//     } catch (e) {
//       if (mounted) {
//         ScaffoldMessenger.of(context).showSnackBar(
//           SnackBar(content: Text('Failed to post comment: ${e.toString()}')),
//         );
//       }
//     } finally {
//       if (mounted) setState(() => _isSubmitting = false);
//     }
//   }
//
//   Future<void> _handleDelete(String commentId, String? userId) async {
//     if (_auth.currentUser?.uid != userId) return;
//
//     try {
//       await _db.collection('products').doc(widget.productId).collection('comments').doc(commentId).delete();
//       // Optional: Show success message
//     } catch (e) {
//       if (mounted) {
//         ScaffoldMessenger.of(context).showSnackBar(
//           SnackBar(content: Text('Failed to delete comment: ${e.toString()}')),
//         );
//       }
//     }
//   }
//
//   // --- Widget Builders ---
//
//   Widget _buildCommentInput() {
//     final bool canPost = !_isSubmitting && _textController.text.trim().isNotEmpty;
//     return Container(
//       margin: const EdgeInsets.only(bottom: 16, top: 16),
//       padding: const EdgeInsets.all(12),
//       decoration: BoxDecoration(
//         color: const Color(0xfff1f1f1),
//         borderRadius: BorderRadius.circular(10),
//       ),
//       child: Column(
//         children: [
//           TextField(
//             controller: _textController,
//             decoration: InputDecoration(
//               hintText: "Write a comment...",
//               hintStyle: const TextStyle(color: Colors.grey),
//               border: OutlineInputBorder(
//                 borderRadius: BorderRadius.circular(8),
//                 borderSide: const BorderSide(color: Color(0xffcccccc)),
//               ),
//               filled: true,
//               fillColor: Colors.white,
//               contentPadding: const EdgeInsets.all(10),
//             ),
//             style: const TextStyle(color: Colors.black, fontSize: 15),
//             keyboardType: TextInputType.multiline,
//             minLines: 3,
//             maxLines: 5,
//           ),
//           const SizedBox(height: 10),
//           ElevatedButton(
//             onPressed: canPost ? _handlePost : null,
//             style: ElevatedButton.styleFrom(
//               backgroundColor: const Color(0xff00b05b),
//               padding: const EdgeInsets.symmetric(vertical: 10),
//               minimumSize: const Size(double.infinity, 40),
//             ),
//             child: Text(
//               _isSubmitting ? 'Posting...' : 'Post',
//               style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 16),
//             ),
//           ),
//         ],
//       ),
//     );
//   }
//
//   Widget _buildCommentItem(Comment item) {
//     final String initial = item.userName.isNotEmpty ? item.userName.substring(0, 1).toUpperCase() : '?';
//     final bool isUserComment = item.userId == _auth.currentUser?.uid;
//
//     return Container(
//       padding: const EdgeInsets.all(12),
//       margin: const EdgeInsets.only(bottom: 10),
//       decoration: BoxDecoration(
//         color: const Color(0xfff9f9f9),
//         borderRadius: BorderRadius.circular(8),
//         boxShadow: [
//           BoxShadow(
//             color: Colors.black.withOpacity(0.05),
//             spreadRadius: 1,
//             blurRadius: 3,
//             offset: const Offset(0, 1),
//           ),
//         ],
//       ),
//       child: Row(
//         crossAxisAlignment: CrossAxisAlignment.start,
//         children: [
//           // Avatar
//           Container(
//             width: 40, height: 40, borderRadius: 20,
//             color: const Color(0xff00b05b),
//             alignment: Alignment.center,
//             margin: const EdgeInsets.only(right: 12),
//             child: Text(initial, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18)),
//           ),
//           // Content
//           Expanded(
//             child: Column(
//               crossAxisAlignment: CrossAxisAlignment.start,
//               children: [
//                 Text(item.userName, style: const TextStyle(fontWeight: FontWeight.w600, color: Color(0xff00b05b), fontSize: 15)),
//                 const SizedBox(height: 4),
//                 Text(item.text, style: const TextStyle(color: Color(0xff333333), fontSize: 14)),
//                 if (isUserComment)
//                   GestureDetector(
//                     onTap: () => _handleDelete(item.id, item.userId),
//                     child: const Padding(
//                       padding: EdgeInsets.only(top: 6),
//                       child: Text('Delete', style: TextStyle(color: Colors.red, fontSize: 13)),
//                     ),
//                   ),
//               ],
//             ),
//           ),
//         ],
//       ),
//     );
//   }
//
//   @override
//   Widget build(BuildContext context) {
//     // 1. Get the stream reference
//     final commentsStream = _db.collection('products').doc(widget.productId).collection('comments')
//         .where('deleted', isEqualTo: false) // Filter out deleted comments (based on RN logic)
//         .orderBy('createdAt', descending: true)
//         .snapshots();
//
//     return Scaffold(
//       appBar: AppBar(
//         title: const Text('Comments'),
//         backgroundColor: const Color(0xff00b05b),
//         foregroundColor: Colors.white,
//       ),
//       body: Column(
//         children: [
//           // 1. Input Box (Always visible at the top)
//           _buildCommentInput(),
//
//           // 2. Comments List (Real-time update via StreamBuilder)
//           Expanded(
//             child: StreamBuilder<QuerySnapshot>(
//               stream: commentsStream,
//               builder: (context, snapshot) {
//                 if (snapshot.connectionState == ConnectionState.waiting) {
//                   return const Center(child: CircularProgressIndicator());
//                 }
//                 if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
//                   return const Center(child: Text('No comments yet.'));
//                 }
//
//                 // Map Firestore documents to our Comment model
//                 final comments = snapshot.data!.docs.map((doc) => Comment.fromMap(doc.data() as Map<String, dynamic>, doc.id)).toList();
//
//                 return ListView.builder(
//                   padding: const EdgeInsets.symmetric(horizontal: 16),
//                   itemCount: comments.length,
//                   itemBuilder: (context, index) {
//                     return _buildCommentItem(comments[index]);
//                   },
//                 );
//               },
//             ),
//           ),
//         ],
//       ),
//     );
//   }
// }