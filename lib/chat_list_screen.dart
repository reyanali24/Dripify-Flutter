import 'dart:async';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart'; // For date formatting

// --- Constants ---
const Color PRIMARY_COLOR = Color(0xff00b05b);
const Color AVATAR_COLOR = PRIMARY_COLOR;

// --- User Info Cache ---
final Map<String, String> _userNameCache = {};

// --- Utility Function ---
Future<String> _fetchUserName(String userId) async {
  if (_userNameCache.containsKey(userId)) {
    return _userNameCache[userId]!;
  }

  try {
    final docSnap = await FirebaseFirestore.instance.collection('users').doc(userId).get();
    if (docSnap.exists) {
      final name = docSnap.data()?['name'] ?? 'Unknown User';
      _userNameCache[userId] = name;
      return name;
    }
  } catch (e) {
    print('Error fetching user name for $userId: $e');
  }
  _userNameCache[userId] = 'Unknown User';
  return 'Unknown User';
}

class ChatListScreen extends StatefulWidget {
  const ChatListScreen({super.key});

  @override
  State<ChatListScreen> createState() => _ChatListScreenState();
}

class _ChatListScreenState extends State<ChatListScreen> {
  final User? _user = FirebaseAuth.instance.currentUser;

  // --- UI Components ---

  Widget _buildChatListItem(BuildContext context, Map<String, dynamic> chat) {
    if (_user == null) return const SizedBox.shrink();

    final String otherUserId = chat['participants'].firstWhere(
          (id) => id != _user!.uid,
      orElse: () => '',
    );

    // Use FutureBuilder to fetch the user name asynchronously with caching
    return FutureBuilder<String>(
      future: _fetchUserName(otherUserId),
      builder: (context, snapshot) {
        final otherUserName = snapshot.data ?? 'Loading...';

        // FIX: Replaced .charAt(0) with Dart's string index operator [0]
        final firstLetter = otherUserName.isNotEmpty ? otherUserName[0].toUpperCase() : '?';

        final Timestamp? updatedAt = chat['updatedAt'] as Timestamp?;
        final timeString = updatedAt != null
            ? DateFormat.yMMMd().add_jm().format(updatedAt.toDate())
            : 'N/A';
        final lastMessage = chat['lastMessage'] ?? 'No message.';

        return GestureDetector(
          onTap: () {
            // 🚩 NAVIGATION TO CHAT SCREEN IS HERE
            Navigator.of(context).pushNamed(
              '/ChatScreen', // Must match the named route in main.dart
              arguments: {
                'senderId': _user!.uid,
                'receiverId': otherUserId,
              },
            );
          },
          child: Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.1),
                  blurRadius: 2,
                  offset: const Offset(0, 1),
                ),
              ],
            ),
            child: Row(
              children: [
                // Avatar
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(21),
                    color: AVATAR_COLOR,
                  ),
                  child: Center(
                    child: Text(
                      firstLetter,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 18,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),

                // Text Container
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Flexible(
                            child: Text(
                              otherUserName,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 16,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          Text(
                            timeString,
                            style: const TextStyle(
                              color: Color(0xFF888888),
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        lastMessage,
                        style: const TextStyle(
                          color: Color(0xFF444444),
                          fontSize: 14,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // --- Main Build Method ---

  @override
  Widget build(BuildContext context) {
    if (_user == null) {
      return const Scaffold(
        body: Center(
          child: Text('Please log in to view your chat list.'),
        ),
      );
    }

    final chatsQuery = FirebaseFirestore.instance
        .collection('chats')
        .where('participants', arrayContains: _user!.uid)
        .orderBy('updatedAt', descending: true)
        .snapshots();

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        automaticallyImplyLeading: false,
        title: const Text('All Chats', style: TextStyle(
          fontSize: 24,
          fontWeight: FontWeight.bold,
          color: Colors.black,
        )),
        toolbarHeight: 70,
      ),

      body: StreamBuilder<QuerySnapshot>(
        stream: chatsQuery,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(child: Text('Error loading chats: ${snapshot.error}'));
          }

          final chatDocs = snapshot.data!.docs;

          if (chatDocs.isEmpty) {
            return const Center(
              child: Text(
                'No chats right now',
                style: TextStyle(fontSize: 16, color: Color(0xFF666666)),
              ),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
            itemCount: chatDocs.length,
            itemBuilder: (context, index) {
              final chatData = chatDocs[index].data() as Map<String, dynamic>;
              return _buildChatListItem(context, chatData);
            },
          );
        },
      ),
    );
  }
}