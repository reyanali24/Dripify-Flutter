import 'dart:async';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

// --- Data Model for Comment ---
class CommentModel {
  final String id;
  final String userId;
  final String userName;
  final String text;
  final Timestamp? createdAt;

  CommentModel.fromFirestore(DocumentSnapshot doc)
      : id = doc.id,
        userId = doc['userId'] ?? '',
        userName = doc['userName'] ?? 'Anonymous',
        text = doc['text'] ?? '',
        createdAt = doc['createdAt'] as Timestamp?;

  // Utility to get the first letter of the username
  String get initial => userName.isNotEmpty ? userName[0].toUpperCase() : '?';
}

// --- Constants ---
const Color PRIMARY_COLOR = Color(0xff00b05b);
const Color AVATAR_COLOR = PRIMARY_COLOR;
const Color DELETE_COLOR = Colors.red;

class CommentsScreen extends StatefulWidget {
  // We expect productId to be passed via the constructor, replacing route.params
  final String productId;

  const CommentsScreen({super.key, required this.productId});

  @override
  State<CommentsScreen> createState() => _CommentsScreenState();
}

class _CommentsScreenState extends State<CommentsScreen> {
  // --- State Variables ---
  List<CommentModel> _comments = [];
  String _text = '';
  bool _submitting = false;

  // --- Controllers & Firebase ---
  final TextEditingController _textController = TextEditingController();
  final User? _currentUser = FirebaseAuth.instance.currentUser;
  StreamSubscription<QuerySnapshot>? _commentsSubscription;

  // --- Lifecycle & Data Fetching ---

  @override
  void initState() {
    super.initState();
    _fetchComments();

    _textController.addListener(() {
      setState(() {
        _text = _textController.text;
      });
    });
  }

  @override
  void dispose() {
    _commentsSubscription?.cancel();
    _textController.dispose();
    super.dispose();
  }

  void _fetchComments() {
    final q = FirebaseFirestore.instance
        .collection('products')
        .doc(widget.productId)
        .collection('comments')
        .where('deleted', isEqualTo: false) // Filtering based on the RN logic
        .orderBy('createdAt', descending: true);

    _commentsSubscription = q.snapshots().listen((snapshot) {
      final arr = snapshot.docs
          .map((d) => CommentModel.fromFirestore(d))
          .toList();
      if (mounted) {
        setState(() {
          _comments = arr;
        });
      }
    }, onError: (err) {
      print('Error fetching comments: $err');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Failed to load comments.')),
        );
      }
    });
  }

  // --- Actions ---

  void _handlePost() async {
    if (_currentUser == null) {
      _showAlert('Error', 'You must be logged in.');
      return;
    }
    final trimmed = _text.trim();
    if (trimmed.isEmpty) return;

    setState(() => _submitting = true);

    // Get display name, falling back to email if null
    final userName = _currentUser!.displayName ?? _currentUser!.email?.split('@').first ?? 'Anonymous';

    try {
      await FirebaseFirestore.instance
          .collection('products')
          .doc(widget.productId)
          .collection('comments')
          .add({
        'userId': _currentUser!.uid,
        'userName': userName,
        'text': trimmed,
        'createdAt': FieldValue.serverTimestamp(),
        'deleted': false,
      });
      _textController.clear();
      FocusScope.of(context).unfocus(); // Dismiss keyboard
    } catch (e) {
      _showAlert('Error', 'Failed to post comment.');
      print('Comment post error: $e');
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }

  void _handleDelete(String id, String userId) async {
    if (_currentUser?.uid != userId) return;

    // Use an alert dialog for confirmation
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Confirm Delete'),
        content: const Text('Are you sure you want to delete this comment?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Delete', style: TextStyle(color: DELETE_COLOR)),
          ),
        ],
      ),
    ) ?? false;

    if (!confirmed) return;

    try {
      // NOTE: The original RN code used deleteDoc(), but the listener filter 'c.deleted'
      // suggests it might have been intended as a soft delete (update 'deleted': true).
      // Sticking strictly to the original function:
      await FirebaseFirestore.instance
          .collection('products')
          .doc(widget.productId)
          .collection('comments')
          .doc(id)
          .delete();

      // If the original Firestore logic was a soft delete:
      /*
      await FirebaseFirestore.instance
          .collection('products')
          .doc(widget.productId)
          .collection('comments')
          .doc(id)
          .update({'deleted': true});
      */
    } catch (e) {
      _showAlert('Error', 'Failed to delete.');
    }
  }

  void _showAlert(String title, String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  // --- UI Components ---

  Widget _buildCommentItem(CommentModel item) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF9F9F9),
        borderRadius: BorderRadius.circular(8),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            offset: const Offset(0, 1),
            blurRadius: 2,
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Avatar
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AVATAR_COLOR,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Center(
              child: Text(
                item.initial,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 18,
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),

          // Content
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.userName,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    color: PRIMARY_COLOR,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  item.text,
                  style: const TextStyle(
                    color: Color(0xFF333333),
                    fontSize: 14,
                  ),
                ),
                // Delete Button
                if (item.userId == _currentUser?.uid)
                  GestureDetector(
                    onTap: () => _handleDelete(item.id, item.userId),
                    child: const Padding(
                      padding: EdgeInsets.only(top: 6),
                      child: Text(
                        'Delete',
                        style: TextStyle(
                          color: DELETE_COLOR,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInputBox() {
    final bool isDisabled = _submitting || _text.trim().isEmpty;

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F1F1),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        children: [
          TextField(
            controller: _textController,
            decoration: InputDecoration(
              hintText: "Write a comment...",
              hintStyle: const TextStyle(color: Colors.grey),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: const BorderSide(color: Color(0xFFCCCCCC)),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: const BorderSide(color: Color(0xFFCCCCCC)),
              ),
              filled: true,
              fillColor: Colors.white,
              contentPadding: const EdgeInsets.all(10),
            ),
            style: const TextStyle(color: Colors.black, fontSize: 15),
            maxLines: 4,
            minLines: 2,
          ),
          const SizedBox(height: 10),

          ElevatedButton(
            onPressed: isDisabled ? null : _handlePost,
            style: ElevatedButton.styleFrom(
              backgroundColor: isDisabled ? const Color(0xFFCCCCCC) : PRIMARY_COLOR,
              padding: const EdgeInsets.symmetric(vertical: 10),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
              minimumSize: const Size(double.infinity, 40),
              elevation: 0,
            ),
            child: Text(
              _submitting ? 'Posting...' : 'Post',
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w600,
                fontSize: 16,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // --- Main Build Method ---

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Comments', style: TextStyle(color: Colors.black)),
        backgroundColor: Colors.white,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.black),
      ),
      backgroundColor: Colors.white,

      // Use Column for the ListHeaderComponent emulation (input box)
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: _buildInputBox(), // Input box at the top
          ),

          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: _comments.length,
              itemBuilder: (context, index) {
                return _buildCommentItem(_comments[index]);
              },
            ),
          ),
        ],
      ),
    );
  }
}