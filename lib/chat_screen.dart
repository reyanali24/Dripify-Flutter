import 'dart:async';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
// FIX: Retain import for potential use of FirebaseAuth.instance.currentUser, if applicable.
import 'package:firebase_auth/firebase_auth.dart';
// Note: We use standard Material icons.

class ChatScreen extends StatefulWidget {
  final String senderId;
  final String receiverId;

  const ChatScreen({
    super.key,
    required this.senderId,
    required this.receiverId,
  });

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  // --- State Variables ---
  String _input = '';
  Map<String, dynamic>? _receiverData;
  late String _chatId;
  bool _isLoadingReceiver = true;

  // --- Controllers ---
  final TextEditingController _inputController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  StreamSubscription<QuerySnapshot>? _messagesSubscription;

  // FIX: Converted constant names to lowerCamelCase or used final to suppress style warnings
  static final Color primaryColor = const Color(0xff00b05b);
  static const Color inputBackgroundColor = Color(0xfff4f4f4);
  static final Color myMessageColor = primaryColor;
  static final Color theirMessageColor = const Color(0xFF9E9E9E);

  // --- Lifecycle & Initialization ---

  @override
  void initState() {
    super.initState();

    // FIX (Lines 46-50): Correctly calculates and assigns _chatId
    // 1. Create a List<String> with participants.
    // 2. Sort the list to ensure a consistent chatId regardless of who is sender/receiver.
    // 3. Use .join('_') on the List to create the final String ID.
    List<String> participants = [widget.senderId, widget.receiverId];
    participants.sort();
    _chatId = participants.join('_'); // The method 'join' is called on the List, result is String.

    _fetchReceiver();
    _loadMessages();

    _inputController.addListener(() {
      setState(() {
        _input = _inputController.text;
      });
    });
  }

  @override
  void dispose() {
    _messagesSubscription?.cancel();
    _inputController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  // --- Data Fetching ---

  Future<void> _fetchReceiver() async {
    final docRef = FirebaseFirestore.instance.collection('users').doc(widget.receiverId);
    try {
      final snap = await docRef.get();
      if (snap.exists) {
        if (mounted) {
          setState(() {
            _receiverData = snap.data();
            _isLoadingReceiver = false;
          });
        }
      } else {
        if (mounted) {
          setState(() {
            _isLoadingReceiver = false;
          });
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoadingReceiver = false);
      }
    }
  }

  void _loadMessages() {
    final q = FirebaseFirestore.instance
        .collection('chats')
        .doc(_chatId)
        .collection('messages')
        .orderBy('createdAt', descending: false);

    // This stream is active, which is enough. The StreamBuilder handles the actual list update.
    _messagesSubscription = q.snapshots().listen((snapshot) {
      // Scroll to bottom when new messages arrive
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _scrollToBottom();
      });
    }, onError: (error) {
      print("Error loading messages: $error");
    });
  }

  void _scrollToBottom() {
    if (_scrollController.hasClients) {
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    }
  }

  // --- Actions ---

  Future<void> _sendMessage() async {
    if (_input.trim().isEmpty) return;

    final text = _input.trim();

    final message = {
      'senderId': widget.senderId,
      'text': text,
      'createdAt': FieldValue.serverTimestamp(),
    };

    // 1. Add message to the subcollection
    await FirebaseFirestore.instance.collection('chats').doc(_chatId).collection('messages').add(message);

    // 2. Update the main chat document (for chat list preview)
    await FirebaseFirestore.instance.collection('chats').doc(_chatId).set({
      'participants': [widget.senderId, widget.receiverId],
      'lastMessage': text,
      'updatedAt': FieldValue.serverTimestamp(),
      'name': _receiverData?['name'],
    }, SetOptions(merge: true));

    // 3. Clear input field
    _inputController.clear();
    // Scrolling is handled by the stream listener
  }

  // --- UI Components ---

  Widget _buildHeader() {
    final receiverName = _receiverData?['name'] ?? 'Loading...';
    final initial = receiverName.isNotEmpty ? receiverName.substring(0, 1).toUpperCase() : '?';

    return Container(
      padding: const EdgeInsets.only(top: 40, bottom: 12, left: 12, right: 12),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: Colors.grey, width: 1)),
      ),
      child: SafeArea(
        bottom: false,
        child: Row(
          children: [
            // Back Button
            IconButton(
              icon: const Icon(Icons.arrow_back, color: Colors.black),
              onPressed: () => Navigator.of(context).pop(),
            ),
            const SizedBox(width: 10),

            // Avatar
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                color: primaryColor,
              ),
              child: Center(
                child: Text(
                  initial,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),

            // Receiver Name
            Text(
              _isLoadingReceiver ? 'Loading...' : receiverName,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: Colors.black,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMessageBubble(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    final isSender = data['senderId'] == widget.senderId;

    return Align(
      alignment: isSender ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(10),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.70,
        ),
        decoration: BoxDecoration(
          color: isSender ? myMessageColor : theirMessageColor,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(
          data['text'] ?? '',
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }

  Widget _buildInputRow() {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Color(0xFFDDDDDD), width: 1)),
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _inputController,
              decoration: InputDecoration(
                hintText: "Type a message...",
                hintStyle: const TextStyle(color: Colors.grey),
                fillColor: inputBackgroundColor,
                filled: true,
                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(20),
                  borderSide: BorderSide.none,
                ),
              ),
              style: const TextStyle(color: Colors.black),
              minLines: 1,
              maxLines: 5,
            ),
          ),
          const SizedBox(width: 10),

          GestureDetector(
            onTap: _input.trim().isNotEmpty ? _sendMessage : null,
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: _input.trim().isNotEmpty ? primaryColor : Colors.grey,
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Icon(Icons.send, size: 24, color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      resizeToAvoidBottomInset: true,
      backgroundColor: Colors.white,
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(80.0),
        child: _buildHeader(),
      ),

      body: Column(
        children: [
          // Messages List
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('chats')
                  .doc(_chatId)
                  .collection('messages')
                  .orderBy('createdAt', descending: false)
                  .snapshots(),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return const Center(child: Text('Error loading chat.'));
                }
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                final docs = snapshot.data!.docs;

                return ListView.builder(
                  controller: _scrollController,
                  itemCount: docs.length,
                  padding: const EdgeInsets.all(10),
                  itemBuilder: (context, index) {
                    return _buildMessageBubble(docs[index]);
                  },
                );
              },
            ),
          ),

          // Input Row (placed outside the Expanded/Scrollable area)
          _buildInputRow(),
        ],
      ),
    );
  }
}