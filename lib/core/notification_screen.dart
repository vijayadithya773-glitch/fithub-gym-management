// lib/core/notification_screen.dart
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';

class NotificationScreen extends StatefulWidget {
  final String userId;
  const NotificationScreen({super.key, required this.userId});

  @override
  State<NotificationScreen> createState() => _NotificationScreenState();
}

class _NotificationScreenState extends State<NotificationScreen> {
  @override
  void initState() {
    super.initState();
    _cleanupOldNotifications();
  }

  Future<void> _cleanupOldNotifications() async {
    try {
      final now = DateTime.now();
      final oneDayAgo = now.subtract(const Duration(hours: 24));
      
      final snapshots = await FirebaseFirestore.instance
          .collection('users')
          .doc(widget.userId)
          .collection('notifications')
          .where('timestamp', isLessThan: Timestamp.fromDate(oneDayAgo))
          .get();

      if (snapshots.docs.isNotEmpty) {
        final batch = FirebaseFirestore.instance.batch();
        for (var doc in snapshots.docs) {
          batch.delete(doc.reference);
        }
        await batch.commit();
      }
    } catch (e) {
      debugPrint("Cleanup Error: $e");
    }
  }

  @override
  Widget build(BuildContext context) {
    final oneDayAgo = DateTime.now().subtract(const Duration(hours: 24));

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: const Text("NOTIFICATIONS", style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
        backgroundColor: Colors.black,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('users')
            .doc(widget.userId)
            .collection('notifications')
            .where('timestamp', isGreaterThan: Timestamp.fromDate(oneDayAgo))
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) return Center(child: Text("Error: ${snapshot.error}", style: const TextStyle(color: Colors.red)));
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator(color: Colors.redAccent));
          
          // Client-side sorting because composite indexes are required for where + orderBy
          final docs = snapshot.data!.docs;
          docs.sort((a, b) {
            final aTime = (a.data() as Map<String, dynamic>)['timestamp'] as Timestamp?;
            final bTime = (b.data() as Map<String, dynamic>)['timestamp'] as Timestamp?;
            return (bTime ?? Timestamp.now()).compareTo(aTime ?? Timestamp.now());
          });

          if (docs.isEmpty) {
            return const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.notifications_off_outlined, size: 64, color: Colors.grey),
                  SizedBox(height: 16),
                  Text("No notifications for now.", style: TextStyle(color: Colors.grey)),
                ],
              ),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: docs.length,
            itemBuilder: (context, index) {
              final data = docs[index].data() as Map<String, dynamic>;
              final timestamp = (data['timestamp'] as Timestamp?)?.toDate() ?? DateTime.now();
              final isPublic = data['type'] == 'public';

              return Card(
                color: const Color(0xFF1E1E1E),
                margin: const EdgeInsets.only(bottom: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: BorderSide(color: isPublic ? Colors.orange.withAlpha(50) : Colors.blue.withAlpha(50)),
                ),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: (isPublic ? Colors.orange : Colors.blue).withAlpha(30),
                    child: Icon(isPublic ? Icons.campaign : Icons.info_outline, color: isPublic ? Colors.orange : Colors.blue),
                  ),
                  title: Text(data['title'] ?? 'Notification', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 4),
                      Text(data['message'] ?? '', style: const TextStyle(color: Colors.white70)),
                      const SizedBox(height: 8),
                      Text(
                        DateFormat('hh:mm a').format(timestamp),
                        style: const TextStyle(color: Colors.grey, fontSize: 10),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
