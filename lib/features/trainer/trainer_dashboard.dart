import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'package:table_calendar/table_calendar.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:fl_chart/fl_chart.dart';
import '../../core/notification_screen.dart';

class TrainerDashboard extends StatefulWidget {
  const TrainerDashboard({super.key});

  @override
  State<TrainerDashboard> createState() => _TrainerDashboardState();
}

class _TrainerDashboardState extends State<TrainerDashboard> {
  final User? currentUser = FirebaseAuth.instance.currentUser;

  String formatDate(Timestamp? timestamp) {
    if (timestamp == null) return "N/A";
    return DateFormat('dd MMM yyyy').format(timestamp.toDate());
  }

  @override
  Widget build(BuildContext context) {
    if (currentUser == null) return const Scaffold(body: Center(child: Text("Error: No User Logged In")));

    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance.collection('users').where('uid', isEqualTo: currentUser!.uid).snapshots(),
      builder: (context, trainerSnapshot) {
        if (!trainerSnapshot.hasData) return const Scaffold(backgroundColor: Colors.black, body: Center(child: CircularProgressIndicator(color: Colors.redAccent)));
        if (trainerSnapshot.data!.docs.isEmpty) return const Scaffold(backgroundColor: Colors.black, body: Center(child: Text("Trainer profile not found.", style: TextStyle(color: Colors.grey))));

        var trainerData = trainerSnapshot.data!.docs.first.data();
        String trainerId = trainerSnapshot.data!.docs.first.id; 

        return Scaffold(
          backgroundColor: Colors.black,
          appBar: AppBar(
            title: const Text("TRAINER DASHBOARD", style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: 1.2, color: Colors.white)),
            backgroundColor: Colors.black,
            actions: [
              // NEW: WORKOUT LIBRARY BUTTON (SEPARATE SPACE)
              IconButton(
                icon: const Icon(Icons.fitness_center, color: Colors.orange),
                tooltip: "Manage Workout Library",
                onPressed: () {
                  Navigator.push(context, MaterialPageRoute(builder: (context) => ManageWorkoutsScreen(trainerId: trainerId)));
                },
              ),
              // QR SCANNER BUTTON
              IconButton(
                icon: const Icon(Icons.qr_code_scanner, color: Colors.green),
                onPressed: () {
                  Navigator.push(context, MaterialPageRoute(builder: (context) => QRScannerScreen(trainerId: trainerId)));
                },
              ),
              // NEW: NOTIFICATION ICON
              StreamBuilder<QuerySnapshot>(
                stream: FirebaseFirestore.instance.collection('users').doc(trainerId).collection('notifications').where('read', isEqualTo: false).snapshots(),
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
                      Navigator.push(context, MaterialPageRoute(builder: (context) => NotificationScreen(userId: trainerId)));
                      // Mark all as read when opening
                      for (var doc in snap.data?.docs ?? []) {
                        doc.reference.update({'read': true});
                      }
                    },
                  );
                }
              ),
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
          body: Column(
            children: [
              Container(
                width: double.infinity, padding: const EdgeInsets.all(24),
                decoration: const BoxDecoration(color: Color(0xFF1E1E1E), borderRadius: BorderRadius.vertical(bottom: Radius.circular(30))),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text("Welcome back,", style: TextStyle(color: Colors.grey, fontSize: 16)),
                    Text(trainerData['name'] ?? 'Trainer', style: const TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.bold)),
                    Container(
                      margin: const EdgeInsets.only(top: 10), padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(color: Colors.orange.withAlpha(40), borderRadius: BorderRadius.circular(20)),
                      child: Text("ID: ${trainerData['customId']}", style: const TextStyle(color: Colors.orange, fontWeight: FontWeight.bold)),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 20),
                child: Align(alignment: Alignment.centerLeft, child: Text("MY ASSIGNED CLIENTS", style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold))),
              ),
              const SizedBox(height: 10),
              Expanded(
                child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                  stream: FirebaseFirestore.instance.collection('users').where('assignedTrainerId', isEqualTo: trainerId).snapshots(),
                  builder: (context, clientSnapshot) {
                    if (!clientSnapshot.hasData) return const Center(child: CircularProgressIndicator(color: Colors.orange));
                    var clients = clientSnapshot.data!.docs;

                    if (clients.isEmpty) return Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(Icons.person_off, size: 60, color: Colors.grey[800]), const SizedBox(height: 10), const Text("No clients assigned yet.", style: TextStyle(color: Colors.grey))]));

                    return ListView.builder(
                      padding: const EdgeInsets.all(16), itemCount: clients.length,
                      itemBuilder: (context, index) {
                        var doc = clients[index];
                        var data = doc.data();
                        
                        return Card(
                          color: const Color(0xFF1E1E1E), margin: const EdgeInsets.only(bottom: 12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: Colors.orange.withAlpha(50))),
                          child: InkWell( 
                            borderRadius: BorderRadius.circular(16),
                            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (context) => ClientProgressScreen(trainerId: trainerId, clientId: doc.id, clientName: data['name'] ?? 'Unknown', clientCustomId: data['customId'] ?? 'N/A'))),
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Row(
                                    children: [
                                      CircleAvatar(backgroundColor: Colors.blue.withAlpha(40), child: const Icon(Icons.person, color: Colors.blue)),
                                      const SizedBox(width: 12),
                                      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(data['name'], style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)), Text(data['customId'] ?? 'N/A', style: const TextStyle(color: Colors.grey, fontSize: 12))]),
                                    ],
                                  ),
                                  Row(
                                    children: [
                                      const Icon(Icons.local_fire_department, color: Colors.orange, size: 20),
                                      const SizedBox(width: 4),
                                      Text("${data['streak'] ?? 0}", style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
                                    ],
                                  )
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------
// NEW: MANAGE WORKOUTS SCREEN (SEPARATE SPACE)
// ---------------------------------------------------------------------------
class ManageWorkoutsScreen extends StatefulWidget {
  final String trainerId;
  const ManageWorkoutsScreen({super.key, required this.trainerId});

  @override
  State<ManageWorkoutsScreen> createState() => _ManageWorkoutsScreenState();
}

class _ManageWorkoutsScreenState extends State<ManageWorkoutsScreen> {
  void _showAddWorkoutDialog() {
    final titleCtrl = TextEditingController();
    final planCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E1E),
        title: const Text("Create Workout Template", style: TextStyle(color: Colors.white)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: titleCtrl, style: const TextStyle(color: Colors.white), decoration: const InputDecoration(labelText: "Workout Name (e.g., Leg Day)", labelStyle: TextStyle(color: Colors.grey), filled: true, fillColor: Color(0xFF2C2C2C))),
            const SizedBox(height: 10),
            TextField(controller: planCtrl, maxLines: 4, style: const TextStyle(color: Colors.white), decoration: const InputDecoration(labelText: "Exercises & Reps", labelStyle: TextStyle(color: Colors.grey), filled: true, fillColor: Color(0xFF2C2C2C))),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("Cancel")),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.orange),
            onPressed: () async {
              if (titleCtrl.text.isEmpty || planCtrl.text.isEmpty) return;
              await FirebaseFirestore.instance.collection('users').doc(widget.trainerId).collection('saved_workouts').add({
                'name': titleCtrl.text.trim(),
                'plan': planCtrl.text.trim(),
              });
              if (!ctx.mounted) return;
              Navigator.pop(ctx);
            },
            child: const Text("Save to Library", style: TextStyle(color: Colors.white)),
          ),
        ],
      )
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(title: const Text("My Workout Library"), backgroundColor: const Color(0xFF1E1E1E)),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance.collection('users').doc(widget.trainerId).collection('saved_workouts').snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
          var docs = snapshot.data!.docs;
          
          if (docs.isEmpty) return const Center(child: Text("No saved workouts yet. Click + to add one.", style: TextStyle(color: Colors.grey)));

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: docs.length,
            itemBuilder: (context, index) {
              var data = docs[index].data() as Map<String, dynamic>;
              String docId = docs[index].id;
              
              return Card(
                color: const Color(0xFF2C2C2C),
                child: ListTile(
                  title: Text(data['name'], style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                  subtitle: Text(data['plan'], style: const TextStyle(color: Colors.grey), maxLines: 2, overflow: TextOverflow.ellipsis),
                  trailing: IconButton(
                    icon: const Icon(Icons.delete, color: Colors.redAccent),
                    onPressed: () => FirebaseFirestore.instance.collection('users').doc(widget.trainerId).collection('saved_workouts').doc(docId).delete(),
                  ),
                ),
              );
            }
          );
        }
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showAddWorkoutDialog,
        backgroundColor: Colors.orange,
        icon: const Icon(Icons.add, color: Colors.white),
        label: const Text("New Template", style: TextStyle(color: Colors.white)),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// QR SCANNER SCREEN (FIXED FOR TRAINER ADMIN QR)
// ---------------------------------------------------------------------------
class QRScannerScreen extends StatefulWidget {
  final String trainerId;
  const QRScannerScreen({super.key, required this.trainerId});

  @override
  State<QRScannerScreen> createState() => _QRScannerScreenState();
}

class _QRScannerScreenState extends State<QRScannerScreen> {
  bool isProcessing = false;
  final MobileScannerController controller = MobileScannerController();

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  void _handleScan(String scannedCode) async {
    if (isProcessing) return; 
    
    if (scannedCode.toUpperCase().contains("TRAINER")) {
      setState(() => isProcessing = true);
      DateTime now = DateTime.now();
      String today = DateFormat('yyyy-MM-dd').format(now);
      String yesterday = DateFormat('yyyy-MM-dd').format(now.subtract(const Duration(days: 1)));
      
      try {
        final trainerDocRef = FirebaseFirestore.instance.collection('users').doc(widget.trainerId);
        final logDocRef = trainerDocRef.collection('daily_logs').doc(today);
        
        // 1. Check current status
        var trainerSnap = await trainerDocRef.get();
        var trainerData = trainerSnap.data();
        String? lastDate = trainerData?['lastAttendanceDate'];
        int currentStreak = trainerData?['streak'] ?? 0;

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
        batch.update(trainerDocRef, {
          'streak': newStreak,
          'lastAttendanceDate': today,
        });

        await batch.commit();

        if (!mounted) return;
        await controller.stop();
        if (!mounted) return;
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("✅ Trainer Attendance marked successfully!"), backgroundColor: Colors.green));
      } catch (e) {
        if (!mounted) return;
        await controller.stop();
        if (!mounted) return;
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Error: $e"), backgroundColor: Colors.red));
      }
    } else {
      if (!mounted) return;
      await controller.stop();
      if (!mounted) return;
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("❌ Invalid QR. Scan the TRAINER Check-In code."), backgroundColor: Colors.red));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(title: const Text("Scan Trainer QR", style: TextStyle(color: Colors.white)), backgroundColor: Colors.black, iconTheme: const IconThemeData(color: Colors.white)),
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
          Center(child: Container(width: 250, height: 250, decoration: BoxDecoration(border: Border.all(color: Colors.green, width: 4), borderRadius: BorderRadius.circular(12)))),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// CLIENT PROGRESS SCREEN (CLEANED UP DROPDOWN)
// ---------------------------------------------------------------------------
class ClientProgressScreen extends StatefulWidget {
  final String trainerId, clientId, clientName, clientCustomId;
  const ClientProgressScreen({super.key, required this.trainerId, required this.clientId, required this.clientName, required this.clientCustomId});
  @override
  State<ClientProgressScreen> createState() => _ClientProgressScreenState();
}class _ClientProgressScreenState extends State<ClientProgressScreen> {
  final workoutCtrl = TextEditingController();
  final dietCtrl = TextEditingController();
  bool isSaving = false;
  DateTime _focusedDay = DateTime.now(), _selectedDay = DateTime.now();
  String? selectedSavedWorkout;

  @override
  void initState() {
    super.initState();
    _loadPlansForDate(_selectedDay);
  }

  Future<void> _loadPlansForDate(DateTime date) async {
    var doc = await FirebaseFirestore.instance.collection('users').doc(widget.clientId).collection('daily_logs').doc(DateFormat('yyyy-MM-dd').format(date)).get();
    if (mounted) {
      setState(() { 
        var data = doc.data(); 
        workoutCtrl.text = data?['workoutPlan'] ?? ''; 
        dietCtrl.text = data?['dietPlan'] ?? ''; 
        selectedSavedWorkout = null; 
      });
    }
  }

  Future<void> _savePlans() async {
    setState(() => isSaving = true);
    final messenger = ScaffoldMessenger.of(context); 
    try {
      await FirebaseFirestore.instance.collection('users').doc(widget.clientId).collection('daily_logs').doc(DateFormat('yyyy-MM-dd').format(_selectedDay)).set({
        'workoutPlan': workoutCtrl.text.trim(), 'dietPlan': dietCtrl.text.trim(),
      }, SetOptions(merge: true));
      messenger.showSnackBar(SnackBar(content: Text("Saved for ${DateFormat('MMM dd').format(_selectedDay)}!"), backgroundColor: Colors.green));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text("Error: $e"), backgroundColor: Colors.red));
    } finally {
      if (mounted) setState(() => isSaving = false);
    }
  }

  void _showRestoreStreakDialog(BuildContext context, String clientId, int currentStreak) {
    final streakCtrl = TextEditingController(text: currentStreak.toString());
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E1E),
        title: const Text("Restore Client Streak", style: TextStyle(color: Colors.white)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text("Enter the correct streak count for the client:", style: TextStyle(color: Colors.grey, fontSize: 14)),
            const SizedBox(height: 15),
            TextField(
              controller: streakCtrl,
              keyboardType: TextInputType.number,
              style: const TextStyle(color: Colors.white),
              decoration: const InputDecoration(
                labelText: "Streak Count",
                labelStyle: TextStyle(color: Colors.orange),
                filled: true,
                fillColor: Color(0xFF2C2C2C),
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            const Text("Note: This will also set the last attendance date to 'yesterday' to ensure their next scan continues the streak correctly.", 
              style: TextStyle(color: Colors.white54, fontSize: 12, fontStyle: FontStyle.italic)),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("Cancel")),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.orange),
            onPressed: () async {
              int newStreak = int.tryParse(streakCtrl.text) ?? currentStreak;
              String yesterday = DateFormat('yyyy-MM-dd').format(DateTime.now().subtract(const Duration(days: 1)));
              await FirebaseFirestore.instance.collection('users').doc(clientId).update({
                'streak': newStreak,
                'lastAttendanceDate': yesterday,
              });
              if (!ctx.mounted) return;
              Navigator.pop(ctx);
            },
            child: const Text("Restore", style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: Text(widget.clientName, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)), 
        backgroundColor: Colors.black, 
        actions: [
          IconButton(
            icon: const Icon(Icons.chat, color: Colors.blue),
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (context) => ChatScreen(currentUserId: widget.trainerId, peerId: widget.clientId, peerName: widget.clientName))),
          )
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
                Text("ID: ${widget.clientCustomId}", style: const TextStyle(color: Colors.orange, fontSize: 16, fontWeight: FontWeight.bold)),
                StreamBuilder<DocumentSnapshot>(
                  stream: FirebaseFirestore.instance.collection('users').doc(widget.clientId).snapshots(),
                  builder: (context, snapshot) {
                    if (!snapshot.hasData) return const SizedBox();
                    int streak = (snapshot.data!.data() as Map<String, dynamic>?)?['streak'] ?? 0;
                    return Row(
                      children: [
                        const Icon(Icons.local_fire_department, color: Colors.orange),
                        Text(" $streak ", style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
                        IconButton(
                          icon: const Icon(Icons.restore, color: Colors.grey, size: 20),
                          tooltip: "Restore Streak",
                          onPressed: () => _showRestoreStreakDialog(context, widget.clientId, streak),
                        )
                      ],
                    );
                  }
                ),
              ],
            ),
            const SizedBox(height: 20),
            
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (context) => BodyTrackerScreen(clientId: widget.clientId, isTrainer: true))),
                icon: const Icon(Icons.monitor_weight, color: Colors.white),
                label: const Text("View Client Body Progress", style: TextStyle(color: Colors.white)),
                style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF1E1E1E), padding: const EdgeInsets.all(16), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
              ),
            ),
            const SizedBox(height: 30),

            const Text("ACTIVITY HISTORY", style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 10),
            Card(
              color: const Color(0xFF1E1E1E), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              child: Padding(
                padding: const EdgeInsets.all(8.0),
                child: StreamBuilder<QuerySnapshot>(
                  stream: FirebaseFirestore.instance.collection('users').doc(widget.clientId).collection('daily_logs').snapshots(),
                  builder: (context, snapshot) {
                    Map<String, Map<String, dynamic>> logsMap = {};
                    if (snapshot.hasData) {
                      for (var doc in snapshot.data!.docs) { logsMap[doc.id] = doc.data() as Map<String, dynamic>; }
                    }
                    return TableCalendar(
                      firstDay: DateTime.utc(2020, 1, 1), lastDay: DateTime.utc(2030, 12, 31), focusedDay: _focusedDay,
                      selectedDayPredicate: (day) => isSameDay(_selectedDay, day),
                      onDaySelected: (selectedDay, focusedDay) { setState(() { _selectedDay = selectedDay; _focusedDay = focusedDay; }); _loadPlansForDate(selectedDay); },
                      calendarFormat: CalendarFormat.twoWeeks,
                      headerStyle: const HeaderStyle(formatButtonVisible: false, titleCentered: true, titleTextStyle: TextStyle(color: Colors.white)),
                      daysOfWeekStyle: const DaysOfWeekStyle(weekdayStyle: TextStyle(color: Colors.grey), weekendStyle: TextStyle(color: Colors.orange)),
                      calendarStyle: CalendarStyle(defaultTextStyle: const TextStyle(color: Colors.white), weekendTextStyle: const TextStyle(color: Colors.white70), outsideTextStyle: const TextStyle(color: Colors.white24), todayDecoration: BoxDecoration(color: Colors.white.withAlpha(20), shape: BoxShape.circle), selectedDecoration: const BoxDecoration(color: Colors.orange, shape: BoxShape.circle)),
                    );
                  }
                ),
              ),
            ),
            const SizedBox(height: 30),

            const Text("PLAN WORKOUT:", style: TextStyle(color: Colors.orange, fontSize: 14, fontWeight: FontWeight.bold)),
            const SizedBox(height: 10),
            
            StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance.collection('users').doc(widget.trainerId).collection('saved_workouts').snapshots(),
              builder: (context, snapshot) {
                if (!snapshot.hasData) return const SizedBox();
                var savedWorkouts = snapshot.data!.docs;
                return Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12), decoration: BoxDecoration(color: const Color(0xFF1E1E1E), borderRadius: BorderRadius.circular(12)),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      isExpanded: true, dropdownColor: const Color(0xFF2C2C2C), style: const TextStyle(color: Colors.white),
                      hint: const Text("Select from Library...", style: TextStyle(color: Colors.grey)),
                      value: selectedSavedWorkout,
                      items: savedWorkouts.map((doc) => DropdownMenuItem(value: doc['plan'].toString(), child: Text(doc['name']))).toList(),
                      onChanged: (val) {
                        setState(() { selectedSavedWorkout = val; workoutCtrl.text = val!; });
                      },
                    ),
                  ),
                );
              }
            ),
            const SizedBox(height: 10),
            TextField(controller: workoutCtrl, maxLines: 4, style: const TextStyle(color: Colors.white), decoration: InputDecoration(hintText: "Or type custom workout...", filled: true, fillColor: const Color(0xFF1E1E1E), border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none))),
            
            const SizedBox(height: 20),
            const Text("DIET PLAN:", style: TextStyle(color: Colors.green, fontSize: 14, fontWeight: FontWeight.bold)),
            const SizedBox(height: 10),
            TextField(controller: dietCtrl, maxLines: 4, style: const TextStyle(color: Colors.white), decoration: InputDecoration(filled: true, fillColor: const Color(0xFF1E1E1E), border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none))),
            
            const SizedBox(height: 30),
            SizedBox(
              width: double.infinity, height: 55,
              child: ElevatedButton(
                onPressed: isSaving ? null : _savePlans,
                style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                child: isSaving ? const CircularProgressIndicator(color: Colors.white) : Text("SAVE FOR ${DateFormat('MMM dd').format(_selectedDay).toUpperCase()}", style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
              ),
            ),
            const SizedBox(height: 50), 
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// SHARED: BODY TRACKER SCREEN
// ---------------------------------------------------------------------------
class BodyTrackerScreen extends StatefulWidget {
  final String clientId;
  final bool isTrainer;
  const BodyTrackerScreen({super.key, required this.clientId, required this.isTrainer});

  @override
  State<BodyTrackerScreen> createState() => _BodyTrackerScreenState();
}

class _BodyTrackerScreenState extends State<BodyTrackerScreen> {
  final weightCtrl = TextEditingController();

  void _logWeight() async {
    if (weightCtrl.text.isEmpty) return;
    await FirebaseFirestore.instance.collection('users').doc(widget.clientId).collection('body_metrics').add({
      'weight': double.parse(weightCtrl.text),
      'date': FieldValue.serverTimestamp(),
    });
    weightCtrl.clear();
    if (mounted) Navigator.pop(context);
  }

  void _showAddWeightDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E1E),
        title: const Text("Log Weight", style: TextStyle(color: Colors.white)),
        content: TextField(controller: weightCtrl, keyboardType: TextInputType.number, style: const TextStyle(color: Colors.white), decoration: const InputDecoration(labelText: "Weight (kg)", filled: true, fillColor: Color(0xFF2C2C2C))),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("Cancel")),
          ElevatedButton(onPressed: _logWeight, child: const Text("Save")),
        ],
      )
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(title: const Text("Body Progress"), backgroundColor: Colors.black),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance.collection('users').doc(widget.clientId).collection('body_metrics').orderBy('date').snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
          var docs = snapshot.data!.docs;
          if (docs.isEmpty) return const Center(child: Text("No data logged yet.", style: TextStyle(color: Colors.grey)));

          List<FlSpot> spots = [];
          for (int i = 0; i < docs.length; i++) {
            spots.add(FlSpot(i.toDouble(), (docs[i]['weight'] as num).toDouble()));
          }

          return Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                SizedBox(
                  height: 250,
                  child: LineChart(
                    LineChartData(
                      gridData: const FlGridData(show: false),
                      titlesData: const FlTitlesData(bottomTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)), topTitles: AxisTitles(sideTitles: SideTitles(showTitles: false))),
                      borderData: FlBorderData(show: true, border: Border.all(color: Colors.white10)),
                      lineBarsData: [LineChartBarData(spots: spots, isCurved: true, color: Colors.redAccent, barWidth: 4, belowBarData: BarAreaData(show: true, color: Colors.redAccent.withAlpha(50)))],
                    ),
                  ),
                ),
                const SizedBox(height: 30),
                Expanded(
                  child: ListView.builder(
                    itemCount: docs.length,
                    itemBuilder: (context, index) {
                      var data = docs[index].data() as Map<String, dynamic>;
                      Timestamp? ts = data['date'];
                      return ListTile(
                        leading: const Icon(Icons.monitor_weight, color: Colors.blue),
                        title: Text("${data['weight']} kg", style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                        trailing: Text(ts != null ? DateFormat('dd MMM yyyy').format(ts.toDate()) : "Today", style: const TextStyle(color: Colors.grey)),
                      );
                    }
                  )
                )
              ],
            ),
          );
        }
      ),
      floatingActionButton: widget.isTrainer ? null : FloatingActionButton.extended(
        onPressed: _showAddWeightDialog, backgroundColor: Colors.redAccent, icon: const Icon(Icons.add, color: Colors.white), label: const Text("Log Weight", style: TextStyle(color: Colors.white)),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// SHARED: IN-APP CHAT SCREEN
// ---------------------------------------------------------------------------
class ChatScreen extends StatefulWidget {
  final String currentUserId;
  final String peerId;
  final String peerName;

  const ChatScreen({super.key, required this.currentUserId, required this.peerId, required this.peerName});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final TextEditingController _msgCtrl = TextEditingController();
  late String chatId;

  @override
  void initState() {
    super.initState();
    chatId = widget.currentUserId.hashCode <= widget.peerId.hashCode ? '${widget.currentUserId}_${widget.peerId}' : '${widget.peerId}_${widget.currentUserId}';
  }

  void _sendMessage() async {
    if (_msgCtrl.text.trim().isEmpty) return;
    String msg = _msgCtrl.text.trim();
    _msgCtrl.clear();

    await FirebaseFirestore.instance.collection('chats').doc(chatId).collection('messages').add({
      'senderId': widget.currentUserId,
      'text': msg,
      'timestamp': FieldValue.serverTimestamp(),
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(title: Text(widget.peerName), backgroundColor: const Color(0xFF1E1E1E)),
      body: Column(
        children: [
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance.collection('chats').doc(chatId).collection('messages').orderBy('timestamp', descending: true).snapshots(),
              builder: (context, snapshot) {
                if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
                return ListView.builder(
                  reverse: true,
                  padding: const EdgeInsets.all(16),
                  itemCount: snapshot.data!.docs.length,
                  itemBuilder: (context, index) {
                    var data = snapshot.data!.docs[index].data() as Map<String, dynamic>;
                    bool isMe = data['senderId'] == widget.currentUserId;
                    return Align(
                      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 8, left: 20, right: 20),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(color: isMe ? Colors.blue : const Color(0xFF2C2C2C), borderRadius: BorderRadius.circular(16)),
                        child: Text(data['text'], style: const TextStyle(color: Colors.white)),
                      ),
                    );
                  }
                );
              }
            ),
          ),
          Container(
            padding: const EdgeInsets.all(12),
            color: const Color(0xFF1E1E1E),
            child: Row(
              children: [
                Expanded(child: TextField(controller: _msgCtrl, style: const TextStyle(color: Colors.white), decoration: InputDecoration(hintText: "Type a message...", filled: true, fillColor: Colors.black, border: OutlineInputBorder(borderRadius: BorderRadius.circular(30), borderSide: BorderSide.none)))),
                IconButton(icon: const Icon(Icons.send, color: Colors.blue), onPressed: _sendMessage),
              ],
            ),
          )
        ],
      ),
    );
  }
}