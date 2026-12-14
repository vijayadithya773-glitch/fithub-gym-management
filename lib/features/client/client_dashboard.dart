import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'package:table_calendar/table_calendar.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:mobile_scanner/mobile_scanner.dart'; // NEW IMPORT
import '../trainer/trainer_dashboard.dart'; 
import '../../core/notification_screen.dart';

class ClientDashboard extends StatefulWidget {
  const ClientDashboard({super.key});

  @override
  State<ClientDashboard> createState() => _ClientDashboardState();
}

class _ClientDashboardState extends State<ClientDashboard> {
  final User? currentUser = FirebaseAuth.instance.currentUser;
  DateTime _focusedDay = DateTime.now();
  DateTime _selectedDay = DateTime.now();

  @override
  void initState() {
    super.initState();
    _setupPushNotifications(); 
  }

  Future<void> _setupPushNotifications() async {
    if (currentUser == null) return;
    FirebaseMessaging messaging = FirebaseMessaging.instance;
    NotificationSettings settings = await messaging.requestPermission(alert: true, badge: true, sound: true);

    if (settings.authorizationStatus == AuthorizationStatus.authorized) {
      String? token = await messaging.getToken();
      if (token != null) {
        var querySnapshot = await FirebaseFirestore.instance.collection('users').where('uid', isEqualTo: currentUser!.uid).get();
        if (querySnapshot.docs.isNotEmpty) {
          FirebaseFirestore.instance.collection('users').doc(querySnapshot.docs.first.id).set({'fcmToken': token}, SetOptions(merge: true));
        }
      }
      await messaging.subscribeToTopic('all_users');
    }
  }

  Future<void> _toggleProgress(String clientId, String field, bool currentValue) async {
    await FirebaseFirestore.instance.collection('users').doc(clientId).collection('daily_logs').doc(DateFormat('yyyy-MM-dd').format(_selectedDay)).set({field: !currentValue}, SetOptions(merge: true));
  }

  @override
  Widget build(BuildContext context) {
    if (currentUser == null) return const Scaffold(body: Center(child: Text("Error: No User Logged In")));

    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance.collection('users').where('uid', isEqualTo: currentUser!.uid).snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) return const Scaffold(backgroundColor: Colors.black, body: Center(child: CircularProgressIndicator(color: Colors.redAccent)));
        if (snapshot.data!.docs.isEmpty) return const Scaffold(backgroundColor: Colors.black, body: Center(child: Text("Profile not found.", style: TextStyle(color: Colors.grey))));

        var clientDoc = snapshot.data!.docs.first;
        var clientData = clientDoc.data();
        String clientId = clientDoc.id; 
        String trainerId = clientData['assignedTrainerId'] ?? ''; 
        int streak = clientData['streak'] ?? 0;

        return Scaffold(
          backgroundColor: Colors.black,
          appBar: AppBar(
            title: const Text("MY DASHBOARD", style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: 1.2, color: Colors.white)),
            backgroundColor: Colors.black,
            actions: [
              // NEW: CLIENT QR SCANNER BUTTON
              IconButton(
                icon: const Icon(Icons.qr_code_scanner, color: Colors.greenAccent),
                onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (context) => ClientQRScannerScreen(clientId: clientId))),
              ),
              // NEW: NOTIFICATION ICON
              StreamBuilder<QuerySnapshot>(
                stream: FirebaseFirestore.instance.collection('users').doc(clientId).collection('notifications').where('read', isEqualTo: false).snapshots(),
                builder: (context, snap) {
                  bool hasUnread = snap.hasData && snap.data!.docs.isNotEmpty;
                  return IconButton(
                    icon: Stack(
                      children: [
                        const Icon(Icons.notifications, color: Colors.orange),
                        if (hasUnread)
                          Positioned(
                            right: 0,
                            child: Container(
                              padding: const EdgeInsets.all(1),
                              decoration: BoxDecoration(color: Colors.red, borderRadius: BorderRadius.circular(6)),
                              constraints: const BoxConstraints(minWidth: 12, minHeight: 12),
                            ),
                          )
                      ],
                    ),
                    onPressed: () {
                      Navigator.push(context, MaterialPageRoute(builder: (context) => NotificationScreen(userId: clientId)));
                      // Mark all as read when opening
                      for (var doc in snap.data?.docs ?? []) {
                        doc.reference.update({'read': true});
                      }
                    },
                  );
                }
              ),
              // CHAT ICON
              if (trainerId.isNotEmpty)
                IconButton(
                  icon: const Icon(Icons.chat, color: Colors.blue),
                  onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (context) => ChatScreen(currentUserId: clientId, peerId: trainerId, peerName: "My Trainer"))),
                ),
              // LOGOUT ICON
              IconButton(
                icon: const Icon(Icons.logout, color: Colors.redAccent),
                onPressed: () async {
                  final navigator = Navigator.of(context); 
                  await FirebaseAuth.instance.signOut();
                  navigator.pushReplacementNamed('/');
                },
              ), 
            ],
          ),
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text("Hello, ${clientData['name']}", style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold)),
                        Text("ID: ${clientData['customId']}", style: const TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold)),
                      ],
                    ),
                    // FIRE STREAK UI
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      decoration: BoxDecoration(color: Colors.orange.withAlpha(40), borderRadius: BorderRadius.circular(20)),
                      child: Row(
                        children: [
                          const Icon(Icons.local_fire_department, color: Colors.orange),
                          const SizedBox(width: 4),
                          Text("$streak", style: const TextStyle(color: Colors.orange, fontSize: 20, fontWeight: FontWeight.bold)),
                        ],
                      ),
                    )
                  ],
                ),
                const SizedBox(height: 30),

                // BODY TRACKER BUTTON
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (context) => BodyTrackerScreen(clientId: clientId, isTrainer: false))),
                    icon: const Icon(Icons.show_chart, color: Colors.white),
                    label: const Text("Open Body & Weight Tracker", style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
                    style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF1E1E1E), padding: const EdgeInsets.all(20), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
                  ),
                ),
                const SizedBox(height: 30),

                const Text("MY PROGRESS", style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
                const SizedBox(height: 10),
                
                Card(
                  color: const Color(0xFF1E1E1E), 
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  child: Padding(
                    padding: const EdgeInsets.all(8.0),
                    child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                      stream: FirebaseFirestore.instance.collection('users').doc(clientId).collection('daily_logs').snapshots(),
                      builder: (context, logSnapshot) {
                        Map<String, Map<String, dynamic>> logsMap = {};
                        if (logSnapshot.hasData) {
                          for (var doc in logSnapshot.data!.docs) { logsMap[doc.id] = doc.data(); }
                        }

                        return TableCalendar(
                          firstDay: DateTime.utc(2020, 1, 1), lastDay: DateTime.utc(2030, 12, 31), focusedDay: _focusedDay,
                          selectedDayPredicate: (day) => isSameDay(_selectedDay, day),
                          onDaySelected: (selectedDay, focusedDay) { setState(() { _selectedDay = selectedDay; _focusedDay = focusedDay; }); },
                          calendarFormat: CalendarFormat.twoWeeks, 
                          headerStyle: const HeaderStyle(formatButtonVisible: false, titleCentered: true, titleTextStyle: TextStyle(color: Colors.white)),
                          daysOfWeekStyle: const DaysOfWeekStyle(weekdayStyle: TextStyle(color: Colors.grey), weekendStyle: TextStyle(color: Colors.redAccent)),
                          calendarStyle: CalendarStyle(defaultTextStyle: const TextStyle(color: Colors.white), weekendTextStyle: const TextStyle(color: Colors.white70), outsideTextStyle: const TextStyle(color: Colors.white24), todayDecoration: BoxDecoration(color: Colors.white.withAlpha(20), shape: BoxShape.circle), selectedDecoration: const BoxDecoration(color: Colors.redAccent, shape: BoxShape.circle)),
                          calendarBuilders: CalendarBuilders(
                            markerBuilder: (context, date, events) {
                              String dateStr = DateFormat('yyyy-MM-dd').format(date);
                              if (logsMap.containsKey(dateStr)) {
                                return Positioned(
                                  bottom: 4, 
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center, 
                                    children: [
                                      if (logsMap[dateStr]!['attended'] == true) Container(margin: const EdgeInsets.symmetric(horizontal: 1), width: 6, height: 6, decoration: const BoxDecoration(color: Colors.green, shape: BoxShape.circle)),
                                      if (logsMap[dateStr]!['workoutDone'] == true) Container(margin: const EdgeInsets.symmetric(horizontal: 1), width: 6, height: 6, decoration: const BoxDecoration(color: Colors.blue, shape: BoxShape.circle)),
                                    ]
                                  )
                                );
                              }
                              return null;
                            },
                          ),
                        );
                      }
                    ),
                  ),
                ),
                const SizedBox(height: 30),

                StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                  stream: FirebaseFirestore.instance.collection('users').doc(clientId).collection('daily_logs').doc(DateFormat('yyyy-MM-dd').format(_selectedDay)).snapshots(),
                  builder: (context, dailySnapshot) {
                    bool attended = false, workoutDone = false;
                    String workoutPlan = "No workout assigned.";
                    String dietPlan = "No diet assigned.";

                    if (dailySnapshot.hasData && dailySnapshot.data!.exists) {
                      var dailyData = dailySnapshot.data!.data()!;
                      attended = dailyData['attended'] ?? false; 
                      workoutDone = dailyData['workoutDone'] ?? false;
                      if (dailyData['workoutPlan'] != null && dailyData['workoutPlan'].toString().isNotEmpty) workoutPlan = dailyData['workoutPlan'];
                      if (dailyData['dietPlan'] != null && dailyData['dietPlan'].toString().isNotEmpty) dietPlan = dailyData['dietPlan'];
                    }

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Card(
                          color: const Color(0xFF1E1E1E), 
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: const BorderSide(color: Colors.white10)),
                          child: Column(
                            children: [
                              Padding(
                                padding: const EdgeInsets.all(16.0),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    const Text("Gym Attendance", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
                                    Row(
                                      children: [
                                        Icon(attended ? Icons.check_circle : Icons.cancel, color: attended ? Colors.green : Colors.grey, size: 20),
                                        const SizedBox(width: 8),
                                        Text(attended ? "ATTENDED" : "NOT MARKED", style: TextStyle(color: attended ? Colors.green : Colors.grey, fontWeight: FontWeight.bold, fontSize: 14)),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              const Divider(color: Colors.white12, height: 1),
                              SwitchListTile(title: const Text("I finished my Workout", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)), activeThumbColor: Colors.blue, value: workoutDone, onChanged: (val) => _toggleProgress(clientId, 'workoutDone', workoutDone)),
                            ],
                          ),
                        ),
                        const SizedBox(height: 20),
                        const Text("WORKOUT PLAN", style: TextStyle(color: Colors.orange, fontSize: 12, fontWeight: FontWeight.bold, letterSpacing: 1)),
                        const SizedBox(height: 8),
                        Container(width: double.infinity, padding: const EdgeInsets.all(16), decoration: BoxDecoration(color: const Color(0xFF1E1E1E), borderRadius: BorderRadius.circular(12)), child: Text(workoutPlan, style: const TextStyle(color: Colors.white, height: 1.5))),
                        const SizedBox(height: 20),
                        const Text("DIET PLAN", style: TextStyle(color: Colors.green, fontSize: 12, fontWeight: FontWeight.bold, letterSpacing: 1)),
                        const SizedBox(height: 8),
                        Container(width: double.infinity, padding: const EdgeInsets.all(16), decoration: BoxDecoration(color: const Color(0xFF1E1E1E), borderRadius: BorderRadius.circular(12)), child: Text(dietPlan, style: const TextStyle(color: Colors.white, height: 1.5))),
                        const SizedBox(height: 40),
                      ],
                    );
                  }
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------
// NEW: CLIENT QR SCANNER SCREEN
// ---------------------------------------------------------------------------
class ClientQRScannerScreen extends StatefulWidget {
  final String clientId;
  const ClientQRScannerScreen({super.key, required this.clientId});

  @override
  State<ClientQRScannerScreen> createState() => _ClientQRScannerScreenState();
}

class _ClientQRScannerScreenState extends State<ClientQRScannerScreen> {
  bool isProcessing = false;
  final MobileScannerController controller = MobileScannerController();

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  void _handleScan(String scannedCode) async {
    if (isProcessing) return; // Prevent double scanning
    
    // Check if it's the official Gym QR Code
    if (scannedCode == "FITHUB_CLIENT_CHECKIN") {
      setState(() => isProcessing = true);
      DateTime now = DateTime.now();
      String today = DateFormat('yyyy-MM-dd').format(now);
      String yesterday = DateFormat('yyyy-MM-dd').format(now.subtract(const Duration(days: 1)));
      
      try {
        final clientDocRef = FirebaseFirestore.instance.collection('users').doc(widget.clientId);
        final logDocRef = clientDocRef.collection('daily_logs').doc(today);

        // 1. Check current status
        var clientSnap = await clientDocRef.get();
        var clientData = clientSnap.data();
        String? lastDate = clientData?['lastAttendanceDate'];
        int currentStreak = clientData?['streak'] ?? 0;

        if (lastDate == today) {
          if (!mounted) return;
          await controller.stop();
          if (!mounted) return;
          Navigator.pop(context);
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Already marked attendance for today!"), backgroundColor: Colors.orange));
          return;
        }

        // 2. Calculate Streak
        int newStreak = 1;
        if (lastDate == yesterday) {
          newStreak = currentStreak + 1;
        }

        // 3. Atomic Update using Batch
        WriteBatch batch = FirebaseFirestore.instance.batch();
        batch.set(logDocRef, {'attended': true}, SetOptions(merge: true));
        batch.update(clientDocRef, {
          'streak': newStreak,
          'lastAttendanceDate': today,
        });

        await batch.commit();

        if (!mounted) return;
        await controller.stop();
        if (!mounted) return;
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("✅ Attendance marked successfully! Keep up the streak!"), backgroundColor: Colors.green));
      } catch (e) {
        if (!mounted) return;
        await controller.stop();
        if (!mounted) return;
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Error: $e"), backgroundColor: Colors.red));
      }
    } else {
      // Invalid Code Scanned
      if (!mounted) return;
      await controller.stop();
      if (!mounted) return;
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("❌ Invalid QR Code. Please scan the front desk code."), backgroundColor: Colors.red));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(title: const Text("Scan Front Desk QR", style: TextStyle(color: Colors.white)), backgroundColor: Colors.black, iconTheme: const IconThemeData(color: Colors.white)),
      body: Stack(
        children: [
          MobileScanner(
            controller: controller,
            onDetect: (capture) {
              final List<Barcode> barcodes = capture.barcodes;
              for (final barcode in barcodes) {
                if (barcode.rawValue != null) {
                  _handleScan(barcode.rawValue!);
                  break;
                }
              }
            },
          ),
          // Adding a nice visual overlay for the scanner
          Center(
            child: Container(
              width: 250,
              height: 250,
              decoration: BoxDecoration(
                border: Border.all(color: Colors.redAccent, width: 4),
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
          const Positioned(
            bottom: 50,
            left: 0,
            right: 0,
            child: Text("Point camera at the Gym Check-In code", textAlign: TextAlign.center, style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold, backgroundColor: Colors.black54)),
          )
        ],
      ),
    );
  }
}