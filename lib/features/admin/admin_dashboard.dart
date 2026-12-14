import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:intl/intl.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:table_calendar/table_calendar.dart';

class AdminDashboard extends StatefulWidget {
  const AdminDashboard({super.key});

  @override
  State<AdminDashboard> createState() => _AdminDashboardState();
}

class _AdminDashboardState extends State<AdminDashboard> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final TextEditingController _searchController = TextEditingController();
  String _searchText = "";

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 5, vsync: this);
    _searchController.addListener(() {
      setState(() => _searchText = _searchController.text.toLowerCase().trim());
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  String formatDate(Timestamp? timestamp) {
    if (timestamp == null) return "N/A";
    return DateFormat('dd MMM yyyy').format(timestamp.toDate());
  }

  Future<List<int>> _fetchWeeklyAttendance() async {
    List<int> weeklyCounts = List.filled(7, 0);
    DateTime now = DateTime.now();
    List<String> last7Days = List.generate(7, (i) => DateFormat('yyyy-MM-dd').format(now.subtract(Duration(days: 6 - i))));

    try {
      var clients = await FirebaseFirestore.instance.collection('users').where('role', isEqualTo: 'client').get();
      for (var client in clients.docs) {
        var logs = await FirebaseFirestore.instance.collection('users').doc(client.id).collection('daily_logs').get();
        for (var log in logs.docs) {
          if (log.data()['attended'] == true) {
            int dayIndex = last7Days.indexOf(log.id);
            if (dayIndex != -1) weeklyCounts[dayIndex]++;
          }
        }
      }
    } catch (e) {
      debugPrint("Error: $e");
    }
    return weeklyCounts;
  }

  void _showEditFeeDialog(String docId, String currentAmount) {
    final amountCtrl = TextEditingController(text: currentAmount);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E1E),
        title: const Text("Update Fee Amount", style: TextStyle(color: Colors.white)),
        content: TextField(
          controller: amountCtrl,
          keyboardType: TextInputType.number,
          style: const TextStyle(color: Colors.white),
          decoration: InputDecoration(labelText: "Amount", filled: true, fillColor: const Color(0xFF2C2C2C), border: OutlineInputBorder(borderRadius: BorderRadius.circular(10))),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("Cancel", style: TextStyle(color: Colors.white))),
          ElevatedButton(
            onPressed: () async {
              final navigator = Navigator.of(ctx); 
              await FirebaseFirestore.instance.collection('users').doc(docId).update({'feeAmount': amountCtrl.text, 'feeStatus': 'Unpaid'});
              navigator.pop();
            },
            child: const Text("Update"),
          )
        ],
      ),
    );
  }

  // --- UPDATED: Sends to EVERY user's personal inbox with 'public' tag ---
  void _showGlobalAnnouncementDialog() {
    final titleCtrl = TextEditingController();
    final msgCtrl = TextEditingController();
    bool isSending = false;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (dialogContext, setStateDialog) {
          return AlertDialog(
            backgroundColor: const Color(0xFF1E1E1E),
            title: const Row(
              children: [
                Icon(Icons.campaign, color: Colors.orange),
                SizedBox(width: 8),
                Text("Global Announcement", style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
              ],
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text("This message will be sent to ALL Clients and Trainers.", style: TextStyle(color: Colors.grey, fontSize: 12)),
                const SizedBox(height: 16),
                TextField(controller: titleCtrl, style: const TextStyle(color: Colors.white), decoration: InputDecoration(labelText: "Subject/Title", filled: true, fillColor: const Color(0xFF2C2C2C), border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)))),
                const SizedBox(height: 12),
                TextField(controller: msgCtrl, maxLines: 3, style: const TextStyle(color: Colors.white), decoration: InputDecoration(labelText: "Message", filled: true, fillColor: const Color(0xFF2C2C2C), border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)))),
              ],
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("Cancel", style: TextStyle(color: Colors.grey))),
              ElevatedButton(
                onPressed: isSending ? null : () async {
                  if (titleCtrl.text.isEmpty || msgCtrl.text.isEmpty) return;
                  setStateDialog(() => isSending = true);
                  
                  final navigator = Navigator.of(ctx); 
                  final messenger = ScaffoldMessenger.of(context); 
                  
                  // Fetch all users to blast the message
                  var allUsers = await FirebaseFirestore.instance.collection('users').get();
                  WriteBatch batch = FirebaseFirestore.instance.batch();
                  
                  for (var user in allUsers.docs) {
                    var docRef = FirebaseFirestore.instance.collection('users').doc(user.id).collection('notifications').doc();
                    batch.set(docRef, {
                      'title': titleCtrl.text.trim(),
                      'message': msgCtrl.text.trim(),
                      'timestamp': FieldValue.serverTimestamp(),
                      'type': 'public', // Tag as PUBLIC
                      'read': false,    // triggers the unread badge
                    });
                  }
                  
                  await batch.commit();

                  navigator.pop();
                  messenger.showSnackBar(const SnackBar(content: Text("Announcement Sent to Everyone!"), backgroundColor: Colors.green));
                },
                style: ElevatedButton.styleFrom(backgroundColor: Colors.orange),
                child: isSending ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)) : const Text("Send Blast", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
              )
            ],
          );
        }
      ),
    );
  }


  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("ADMIN CONTROL", style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: 1.5, color: Colors.white)),
        backgroundColor: Colors.black,
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: Colors.redAccent,
          labelColor: Colors.redAccent,
          unselectedLabelColor: Colors.grey,
          isScrollable: true,
          tabs: const [
            Tab(icon: Icon(Icons.dashboard), text: "Overview"),
            Tab(icon: Icon(Icons.people), text: "Clients"),
            Tab(icon: Icon(Icons.fitness_center), text: "Trainers"),
            Tab(icon: Icon(Icons.calendar_month), text: "T-Attendance"),
            Tab(icon: Icon(Icons.currency_rupee), text: "Fees"),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.campaign, color: Colors.orange),
            onPressed: _showGlobalAnnouncementDialog,
          ),
          IconButton(
            icon: const Icon(Icons.qr_code_2, color: Colors.white),
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (context) => const GymQRCodesScreen())),
          ),
          IconButton(
            onPressed: () async {
              final navigator = Navigator.of(context); 
              await FirebaseAuth.instance.signOut();
              navigator.pushReplacementNamed('/');
            },
            icon: const Icon(Icons.logout, color: Colors.redAccent)
          )
        ],
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildOverviewTab(),
          _buildUsersListTab(roleFilter: 'client'),
          _buildUsersListTab(roleFilter: 'trainer'),
          _buildTrainerAttendanceTab(),
          _buildFeesTab(),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (context) => const AddMemberScreen())),
        backgroundColor: Colors.redAccent,
        icon: const Icon(Icons.add, color: Colors.white),
        label: const Text("ADD MEMBER", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
      ),
    );
  }

  Widget _buildOverviewTab() {
    return StreamBuilder(
      stream: FirebaseFirestore.instance.collection('users').snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) return const Center(child: CircularProgressIndicator(color: Colors.redAccent));

        var allDocs = snapshot.data!.docs;
        int clientCount = allDocs.where((doc) => doc['role'] == 'client').length;
        int trainerCount = allDocs.where((doc) => doc['role'] == 'trainer').length;
        int paidCount = allDocs.where((doc) => doc['role'] == 'client' && doc.data()['feeStatus'] == 'Paid').length;
        int unpaidCount = allDocs.where((doc) => doc['role'] == 'client' && doc.data()['feeStatus'] == 'Unpaid').length;

        return SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text("DASHBOARD STATS", style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold)),
              const SizedBox(height: 20),
              Row(
                children: [
                  _buildBigStatCard("TOTAL CLIENTS", clientCount.toString(), Icons.groups, Colors.blue, onTap: () => _tabController.animateTo(1)),
                  const SizedBox(width: 16),
                  _buildBigStatCard("TOTAL TRAINERS", trainerCount.toString(), Icons.fitness_center, Colors.orange, onTap: () => _tabController.animateTo(2)),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  _buildBigStatCard("PAID CLIENTS", paidCount.toString(), Icons.check_circle, Colors.green, onTap: () => Navigator.push(context, MaterialPageRoute(builder: (context) => const FeeDetailsScreen(status: 'Paid')))),
                  const SizedBox(width: 16),
                  _buildBigStatCard("UNPAID CLIENTS", unpaidCount.toString(), Icons.warning, Colors.red, onTap: () => Navigator.push(context, MaterialPageRoute(builder: (context) => const FeeDetailsScreen(status: 'Unpaid')))),
                ],
              ),
              const SizedBox(height: 30),
              const Text("WALK-IN TREND (LAST 7 DAYS)", style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 10),
              _buildAttendanceChart(),
              const SizedBox(height: 100), 
            ],
          ),
        );
      },
    );
  }

  Widget _buildAttendanceChart() {
    return FutureBuilder<List<int>>(
      future: _fetchWeeklyAttendance(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) return Container(height: 220, decoration: BoxDecoration(color: const Color(0xFF1E1E1E), borderRadius: BorderRadius.circular(20)), child: const Center(child: CircularProgressIndicator(color: Colors.redAccent)));
        List<int> counts = snapshot.data!;
        int maxCount = counts.reduce((a, b) => a > b ? a : b);
        if (maxCount == 0) maxCount = 1; 
        List<String> dayLabels = List.generate(7, (i) => DateFormat('EEE').format(DateTime.now().subtract(Duration(days: 6 - i))));

        return Container(
          height: 220,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(color: const Color(0xFF1E1E1E), borderRadius: BorderRadius.circular(20), border: Border.all(color: Colors.white10)),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: List.generate(7, (index) {
              double heightRatio = counts[index] / maxCount;
              bool isToday = index == 6; 
              return Column(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Text(counts[index].toString(), style: TextStyle(color: isToday ? Colors.orange : Colors.white, fontSize: 12, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 500),
                    width: 24, height: 120 * heightRatio, 
                    decoration: BoxDecoration(color: isToday ? Colors.orange : Colors.blueAccent, borderRadius: BorderRadius.circular(6), boxShadow: [if (counts[index] > 0) BoxShadow(color: (isToday ? Colors.orange : Colors.blueAccent).withAlpha(100), blurRadius: 8, offset: const Offset(0, 4))]),
                  ),
                  const SizedBox(height: 12),
                  Text(isToday ? "Today" : dayLabels[index], style: TextStyle(color: isToday ? Colors.orange : Colors.grey, fontSize: 10, fontWeight: isToday ? FontWeight.bold : FontWeight.normal)),
                ],
              );
            }),
          ),
        );
      }
    );
  }

  Widget _buildBigStatCard(String title, String countStr, IconData icon, Color color, {required VoidCallback onTap}) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          height: 160,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFF1E1E1E), borderRadius: BorderRadius.circular(20), border: Border.all(color: color.withAlpha(50), width: 1),
            boxShadow: [BoxShadow(color: color.withAlpha(30), blurRadius: 15, offset: const Offset(0, 5))],
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: color, size: 40),
              const SizedBox(height: 10),
              Text(countStr, style: const TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.bold)),
              Text(title, textAlign: TextAlign.center, style: TextStyle(color: Colors.grey[400], fontSize: 11, fontWeight: FontWeight.bold)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildUsersListTab({required String roleFilter}) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: TextField(
            controller: _searchController,
            style: const TextStyle(color: Colors.white),
            decoration: InputDecoration(
              hintText: "Search ID, Name, or Phone...", 
              hintStyle: const TextStyle(color: Colors.grey), 
              prefixIcon: const Icon(Icons.search, color: Colors.grey), 
              filled: true, 
              fillColor: const Color(0xFF1E1E1E), 
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none)
            ),
          ),
        ),
        Expanded(
          child: StreamBuilder(
            stream: FirebaseFirestore.instance.collection('users').where('role', isEqualTo: roleFilter).snapshots(),
            builder: (context, snapshot) {
              if (!snapshot.hasData) return const Center(child: CircularProgressIndicator(color: Colors.redAccent));
              if (snapshot.data!.docs.isEmpty) return const Center(child: Text("No users found.", style: TextStyle(color: Colors.grey)));
              
              var filteredDocs = snapshot.data!.docs.where((doc) {
                var data = doc.data();
                String id = (data['customId'] ?? '').toString().toLowerCase();
                String name = (data['name'] ?? '').toString().toLowerCase();
                String phone = (data['phone'] ?? '').toString().toLowerCase(); 
                return id.contains(_searchText) || name.contains(_searchText) || phone.contains(_searchText);
              }).toList();

              return ListView.builder(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: filteredDocs.length,
                itemBuilder: (context, index) {
                  var doc = filteredDocs[index];
                  var data = doc.data();
                  String joinDate = formatDate(data['joinDate'] ?? data['createdAt']);
                  String expireDate = data['expireDate'] != null ? formatDate(data['expireDate']) : "N/A";
                  String phoneDisplay = data['phone'] != null && data['phone'].toString().isNotEmpty ? data['phone'] : "No Phone";

                  return Card(
                    color: const Color(0xFF1E1E1E),
                    margin: const EdgeInsets.only(bottom: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    child: InkWell( 
                      borderRadius: BorderRadius.circular(12),
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => AdminMemberProfileScreen(docId: doc.id, userData: data),
                          ),
                        );
                      },
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          children: [
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: CircleAvatar(backgroundColor: roleFilter == 'client' ? Colors.blue.withAlpha(50) : Colors.orange.withAlpha(50), child: Text(data['customId'].toString().substring(0,1), style: const TextStyle(color: Colors.white))),
                              title: Text(data['name'], style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                              subtitle: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text("ID: ${data['customId']}", style: const TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold)),
                                  Text(phoneDisplay, style: const TextStyle(color: Colors.grey, fontSize: 12)),
                                ],
                              ),
                              trailing: IconButton(icon: const Icon(Icons.delete, color: Colors.grey), onPressed: () => FirebaseFirestore.instance.collection('users').doc(doc.id).delete()),
                            ),
                            const Divider(color: Colors.white12),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text("Joined: $joinDate", style: const TextStyle(color: Colors.grey, fontSize: 12)),
                                if(roleFilter == 'client') Text("Exp: $expireDate", style: const TextStyle(color: Colors.white, fontSize: 12)),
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
    );
  }

  Widget _buildFeesTab() {
    return StreamBuilder(
      stream: FirebaseFirestore.instance.collection('users').where('role', isEqualTo: 'client').snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) return const Center(child: CircularProgressIndicator(color: Colors.redAccent));

        var clients = snapshot.data!.docs;
        double totalPaid = 0;
        double totalUnpaid = 0;

        for (var doc in clients) {
          var data = doc.data();
          double amount = double.tryParse(data['feeAmount']?.toString() ?? '0') ?? 0;
          if (data['feeStatus'] == 'Paid') {
            totalPaid += amount;
          } else {
            totalUnpaid += amount;
          }
        }

        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(16.0),
              child: Row(
                children: [
                  _buildBigStatCard("PAID THIS MONTH", "₹${totalPaid.toInt()}", Icons.account_balance_wallet, Colors.green, onTap: () {}),
                  const SizedBox(width: 16),
                  _buildBigStatCard("UNPAID PENDING", "₹${totalUnpaid.toInt()}", Icons.money_off, Colors.redAccent, onTap: () {}),
                ],
              ),
            ),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: clients.length,
                itemBuilder: (context, index) {
                  var doc = clients[index];
                  var data = doc.data();
                  bool isPaid = data['feeStatus'] == 'Paid';
                  String amount = data['feeAmount'] ?? '0';

                  return Card(
                    color: const Color(0xFF1E1E1E),
                    margin: const EdgeInsets.only(bottom: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: isPaid ? Colors.green.withAlpha(80) : Colors.red.withAlpha(128))),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(data['name'], style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
                                  Text("ID: ${data['customId']}", style: const TextStyle(color: Colors.grey)),
                                ],
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                decoration: BoxDecoration(color: isPaid ? Colors.green.withAlpha(40) : Colors.red.withAlpha(40), borderRadius: BorderRadius.circular(20)),
                                child: Text(isPaid ? "PAID" : "UNPAID", style: TextStyle(color: isPaid ? Colors.green : Colors.redAccent, fontWeight: FontWeight.bold)),
                              ),
                            ],
                          ),
                          const Divider(color: Colors.white12, height: 24),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
                                children: [ 
                                  Text("₹$amount", style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18)),
                                  IconButton(icon: const Icon(Icons.edit, size: 16, color: Colors.blue), onPressed: () => _showEditFeeDialog(doc.id, amount))
                                ],
                              ),
                              if (!isPaid)
                                Row(
                                  children: [
                                    IconButton(
                                      icon: const Icon(Icons.notifications_active, color: Colors.orange), 
                                      onPressed: () async {
                                        await FirebaseFirestore.instance.collection('users').doc(doc.id).collection('notifications').add({
                                          'title': 'Fee Reminder',
                                          'message': 'Dear ${data['name']}, your gym fee (₹$amount) is pending. Please clear it soon!',
                                          'timestamp': FieldValue.serverTimestamp(),
                                          'type': 'private',
                                          'read': false,
                                        });
                                        if (context.mounted) {
                                          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Reminder sent to ${data['name']}!"), backgroundColor: Colors.orange));
                                        }
                                      }
                                    ),
                                    ElevatedButton(
                                      onPressed: () {
                                        Navigator.push(
                                          context,
                                          MaterialPageRoute(
                                            builder: (context) => ClientPaymentHistoryScreen(clientId: doc.id, clientName: data['name'], currentFee: amount, currentExpire: data['expireDate']),
                                          ),
                                        );
                                      },
                                      style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
                                      child: const Text("Log Payment", style: TextStyle(color: Colors.white)),
                                    ),
                                  ],
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildTrainerAttendanceTab() {
    return StreamBuilder(
      stream: FirebaseFirestore.instance.collection('users').where('role', isEqualTo: 'trainer').snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) return const Center(child: CircularProgressIndicator(color: Colors.redAccent));
        if (snapshot.data!.docs.isEmpty) return const Center(child: Text("No trainers found.", style: TextStyle(color: Colors.grey)));

        var trainers = snapshot.data!.docs;
        String today = DateFormat('yyyy-MM-dd').format(DateTime.now());

        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: trainers.length,
          itemBuilder: (context, index) {
            var doc = trainers[index];
            var data = doc.data();
            
            return FutureBuilder<DocumentSnapshot>(
              future: FirebaseFirestore.instance.collection('users').doc(doc.id).collection('daily_logs').doc(today).get(),
              builder: (context, logSnapshot) {
                bool isAttendedToday = false;
                if (logSnapshot.hasData && logSnapshot.data!.exists) {
                  isAttendedToday = (logSnapshot.data!.data() as Map<String, dynamic>?)?['attended'] ?? false;
                }

                return Card(
                  color: const Color(0xFF1E1E1E),
                  margin: const EdgeInsets.only(bottom: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: isAttendedToday ? Colors.green.withAlpha(80) : Colors.orange.withAlpha(80))),
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    leading: CircleAvatar(
                      backgroundColor: Colors.orange.withAlpha(40),
                      child: const Icon(Icons.person, color: Colors.orange),
                    ),
                    title: Text(data['name'], style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text("ID: ${data['customId']}", style: const TextStyle(color: Colors.grey)),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Icon(isAttendedToday ? Icons.check_circle : Icons.radio_button_unchecked, color: isAttendedToday ? Colors.green : Colors.grey, size: 16),
                            const SizedBox(width: 4),
                            Text(isAttendedToday ? "Present Today" : "Not Checked-In", style: TextStyle(color: isAttendedToday ? Colors.green : Colors.grey, fontSize: 12, fontWeight: FontWeight.bold)),
                          ],
                        ),
                      ],
                    ),
                    trailing: TextButton(
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => TrainerAttendanceHistoryScreen(trainerId: doc.id, trainerName: data['name'] ?? 'Unknown'),
                          ),
                        );
                      },
                      child: const Text("VIEW HISTORY", style: TextStyle(color: Colors.blue, fontWeight: FontWeight.bold)),
                    ),
                  ),
                );
              },
            );
          },
        );
      },
    );
  }
}

class AdminMemberProfileScreen extends StatelessWidget {
  final String docId;
  final Map<String, dynamic> userData;

  const AdminMemberProfileScreen({super.key, required this.docId, required this.userData});

  void _showPrivateMessageDialog(BuildContext context, String userName) {
    final titleCtrl = TextEditingController();
    final msgCtrl = TextEditingController();
    bool isSending = false;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (dialogContext, setStateDialog) {
          return AlertDialog(
            backgroundColor: const Color(0xFF1E1E1E),
            title: Row(
              children: [
                const Icon(Icons.message, color: Colors.orange),
                const SizedBox(width: 8),
                Expanded(child: Text("Message $userName", style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold))),
              ],
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: titleCtrl, style: const TextStyle(color: Colors.white), decoration: InputDecoration(labelText: "Subject", filled: true, fillColor: const Color(0xFF2C2C2C), border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)))),
                const SizedBox(height: 12),
                TextField(controller: msgCtrl, maxLines: 3, style: const TextStyle(color: Colors.white), decoration: InputDecoration(labelText: "Message", filled: true, fillColor: const Color(0xFF2C2C2C), border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)))),
              ],
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("Cancel", style: TextStyle(color: Colors.grey))),
              ElevatedButton(
                onPressed: isSending ? null : () async {
                  if (titleCtrl.text.isEmpty || msgCtrl.text.isEmpty) return;
                  setStateDialog(() => isSending = true);
                  
                  final navigator = Navigator.of(ctx); 
                  final messenger = ScaffoldMessenger.of(context); 

                  // UPDATED: Now saves as type 'private'
                  await FirebaseFirestore.instance.collection('users').doc(docId).collection('notifications').add({
                    'title': titleCtrl.text.trim(),
                    'message': msgCtrl.text.trim(),
                    'timestamp': FieldValue.serverTimestamp(),
                    'type': 'private', // Tag as PRIVATE
                    'read': false,
                  });

                  navigator.pop();
                  messenger.showSnackBar(SnackBar(content: Text("Message Sent to $userName!"), backgroundColor: Colors.green));
                },
                style: ElevatedButton.styleFrom(backgroundColor: Colors.orange),
                child: isSending ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)) : const Text("Send", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
              )
            ],
          );
        }
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    String role = (userData['role'] ?? 'Member').toString().toUpperCase();
    String name = userData['name'] ?? 'Unknown';
    String customId = userData['customId'] ?? 'N/A';
    String phone = userData['phone'] ?? 'No Phone Added';
    bool isClient = userData['role'] == 'client';

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: Text("$role PROFILE", style: const TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: Colors.black,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Column(
                children: [
                  CircleAvatar(
                    radius: 50,
                    backgroundColor: isClient ? Colors.blue.withAlpha(40) : Colors.orange.withAlpha(40),
                    child: Icon(Icons.person, size: 50, color: isClient ? Colors.blue : Colors.orange),
                  ),
                  const SizedBox(height: 16),
                  Text(name, style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.bold)),
                  Text(customId, style: const TextStyle(color: Colors.redAccent, fontSize: 16, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.phone, color: Colors.grey, size: 16),
                      const SizedBox(width: 8),
                      Text(phone, style: const TextStyle(color: Colors.grey, fontSize: 16)),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 40),

            const Text("MANAGEMENT OPTIONS", style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 16),

            if (isClient) ...[
              _buildOptionCard(
                icon: Icons.history,
                title: "Payment History",
                subtitle: "View & log all past transactions",
                color: Colors.green,
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => ClientPaymentHistoryScreen(clientId: docId, clientName: name, currentFee: userData['feeAmount'] ?? '0', currentExpire: userData['expireDate']),
                    ),
                  );
                },
              ),
            ],

            _buildOptionCard(
              icon: Icons.notifications_active,
              title: "Send Private Message",
              subtitle: "Send a direct notification to this user",
              color: Colors.orange,
              onTap: () => _showPrivateMessageDialog(context, name),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildOptionCard({required IconData icon, required String title, required String subtitle, required Color color, required VoidCallback onTap}) {
    return Card(
      color: const Color(0xFF1E1E1E),
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: ListTile(
        onTap: onTap,
        leading: CircleAvatar(backgroundColor: color.withAlpha(40), child: Icon(icon, color: color)),
        title: Text(title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        subtitle: Text(subtitle, style: const TextStyle(color: Colors.grey)),
        trailing: const Icon(Icons.arrow_forward_ios, color: Colors.grey, size: 16),
      ),
    );
  }
}

class ClientPaymentHistoryScreen extends StatefulWidget {
  final String clientId;
  final String clientName;
  final String currentFee;
  final Timestamp? currentExpire;

  const ClientPaymentHistoryScreen({super.key, required this.clientId, required this.clientName, required this.currentFee, this.currentExpire});

  @override
  State<ClientPaymentHistoryScreen> createState() => _ClientPaymentHistoryScreenState();
}

class _ClientPaymentHistoryScreenState extends State<ClientPaymentHistoryScreen> {

  String formatDate(Timestamp? timestamp) {
    if (timestamp == null) return "N/A";
    return DateFormat('dd MMM yyyy').format(timestamp.toDate());
  }

  void _showAddPaymentDialog() {
    final amountCtrl = TextEditingController(text: widget.currentFee);
    DateTime startDate = widget.currentExpire != null ? widget.currentExpire!.toDate() : DateTime.now();
    DateTime endDate = startDate.add(const Duration(days: 30));

    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder( 
          builder: (dialogContext, setStateDialog) {
            
            Future<void> pickDate(bool isStart) async {
              DateTime? picked = await showDatePicker(
                context: context,
                initialDate: isStart ? startDate : endDate,
                firstDate: DateTime(2020),
                lastDate: DateTime(2030),
                builder: (context, child) => Theme(data: ThemeData.dark().copyWith(colorScheme: const ColorScheme.dark(primary: Colors.redAccent, onPrimary: Colors.white, surface: Color(0xFF1E1E1E))), child: child!),
              );
              if (picked != null) {
                setStateDialog(() {
                  if (isStart) { startDate = picked; } else { endDate = picked; }
                });
              }
            }

            return AlertDialog(
              backgroundColor: const Color(0xFF1E1E1E),
              title: const Text("Log New Payment", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(controller: amountCtrl, keyboardType: TextInputType.number, style: const TextStyle(color: Colors.white), decoration: InputDecoration(labelText: "Amount Paid (₹)", filled: true, fillColor: const Color(0xFF2C2C2C), border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)))),
                    const SizedBox(height: 16),
                    ListTile(contentPadding: EdgeInsets.zero, title: const Text("Cycle Start Date", style: TextStyle(color: Colors.grey, fontSize: 12)), subtitle: Text(DateFormat('dd MMM yyyy').format(startDate), style: const TextStyle(color: Colors.white, fontSize: 16)), trailing: const Icon(Icons.calendar_month, color: Colors.blue), onTap: () => pickDate(true)),
                    const Divider(color: Colors.white12),
                    ListTile(contentPadding: EdgeInsets.zero, title: const Text("Cycle End Date", style: TextStyle(color: Colors.grey, fontSize: 12)), subtitle: Text(DateFormat('dd MMM yyyy').format(endDate), style: const TextStyle(color: Colors.white, fontSize: 16)), trailing: const Icon(Icons.event_busy, color: Colors.redAccent), onTap: () => pickDate(false)),
                  ],
                ),
              ),
              actions: [
                TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("Cancel", style: TextStyle(color: Colors.grey))),
                ElevatedButton(
                  onPressed: () async {
                    final navigator = Navigator.of(ctx); 
                    final messenger = ScaffoldMessenger.of(context); 
                    
                    await FirebaseFirestore.instance.collection('users').doc(widget.clientId).collection('payment_history').add({
                      'amount': amountCtrl.text, 'paidOn': FieldValue.serverTimestamp(), 'validFrom': Timestamp.fromDate(startDate), 'validTo': Timestamp.fromDate(endDate),
                    });
                    await FirebaseFirestore.instance.collection('users').doc(widget.clientId).update({
                      'feeStatus': 'Paid', 'feeAmount': amountCtrl.text, 'expireDate': Timestamp.fromDate(endDate), 
                    });
                    
                    navigator.pop();
                    messenger.showSnackBar(const SnackBar(content: Text("Payment Logged Successfully!"), backgroundColor: Colors.green));
                  },
                  style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
                  child: const Text("Save & Renew", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                )
              ],
            );
          }
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(title: Text("${widget.clientName}'s Payments", style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)), backgroundColor: Colors.black, iconTheme: const IconThemeData(color: Colors.white)),
      body: StreamBuilder(
        stream: FirebaseFirestore.instance.collection('users').doc(widget.clientId).collection('payment_history').orderBy('paidOn', descending: true).snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator(color: Colors.green));
          var payments = snapshot.data!.docs;
          if (payments.isEmpty) return Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(Icons.history, size: 60, color: Colors.grey[800]), const SizedBox(height: 10), const Text("No payments logged yet.", style: TextStyle(color: Colors.grey))]));

          return ListView.builder(
            padding: const EdgeInsets.all(16), itemCount: payments.length,
            itemBuilder: (context, index) {
              var data = payments[index].data();
              return Card(
                color: const Color(0xFF1E1E1E), margin: const EdgeInsets.only(bottom: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: Colors.green.withAlpha(40))),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(children: [const CircleAvatar(backgroundColor: Colors.green, radius: 16, child: Icon(Icons.check, color: Colors.white, size: 16)), const SizedBox(width: 12), Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text("₹${data['amount'] ?? '0'}", style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold)), Text("Paid: ${formatDate(data['paidOn'])}", style: const TextStyle(color: Colors.grey, fontSize: 12))])]),
                          const Icon(Icons.receipt_long, color: Colors.white24),
                        ],
                      ),
                      const Divider(color: Colors.white12, height: 24),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const Text("VALID FROM", style: TextStyle(color: Colors.blue, fontSize: 10, fontWeight: FontWeight.bold)), Text(formatDate(data['validFrom']), style: const TextStyle(color: Colors.white, fontSize: 14))]),
                          const Icon(Icons.arrow_forward, color: Colors.white24, size: 16),
                          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [const Text("VALID UNTIL", style: TextStyle(color: Colors.redAccent, fontSize: 10, fontWeight: FontWeight.bold)), Text(formatDate(data['validTo']), style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold))]),
                        ],
                      )
                    ],
                  ),
                ),
              );
            },
          );
        }
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showAddPaymentDialog, backgroundColor: Colors.green, icon: const Icon(Icons.add, color: Colors.white), label: const Text("LOG PAYMENT", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
      ),
    );
  }
}

class AddMemberScreen extends StatefulWidget {
  const AddMemberScreen({super.key});
  @override
  State<AddMemberScreen> createState() => _AddMemberScreenState();
}

class _AddMemberScreenState extends State<AddMemberScreen> {
  final nameCtrl = TextEditingController();
  final phoneCtrl = TextEditingController(); 
  final passCtrl = TextEditingController();
  final feeCtrl = TextEditingController(text: "0");
  final joinDateCtrl = TextEditingController();
  final expireDateCtrl = TextEditingController();

  String role = 'client';
  String? selectedTrainerId;
  DateTime? _joinDate = DateTime.now();
  DateTime? _expireDate = DateTime.now().add(const Duration(days: 30));
  bool isLoading = false;

  @override
  void initState() {
    super.initState();
    joinDateCtrl.text = DateFormat('yyyy-MM-dd').format(_joinDate!);
    expireDateCtrl.text = DateFormat('yyyy-MM-dd').format(_expireDate!);
  }

  InputDecoration _inputDec(String label, {IconData? icon}) {
    return InputDecoration(
      labelText: label, labelStyle: const TextStyle(color: Colors.grey),
      prefixIcon: icon != null ? Icon(icon, color: Colors.grey) : null,
      filled: true, fillColor: const Color(0xFF2C2C2C),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
    );
  }

  Future<void> _pickDate(bool isJoin) async {
    DateTime? picked = await showDatePicker(
      context: context, initialDate: isJoin ? _joinDate! : _expireDate!, firstDate: DateTime(2020), lastDate: DateTime(2030),
      builder: (context, child) => Theme(data: ThemeData.dark().copyWith(colorScheme: const ColorScheme.dark(primary: Colors.redAccent, onPrimary: Colors.white, surface: Color(0xFF1E1E1E))), child: child!),
    );
    if (picked != null) {
      setState(() {
        if (isJoin) { _joinDate = picked; joinDateCtrl.text = DateFormat('yyyy-MM-dd').format(picked); } 
        else { _expireDate = picked; expireDateCtrl.text = DateFormat('yyyy-MM-dd').format(picked); }
      });
    }
  }

  Future<void> _createUser() async {
    if (nameCtrl.text.isEmpty || passCtrl.text.length < 6 || phoneCtrl.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Fill Name, Phone & Password (min 6)")));
      return;
    }
    setState(() => isLoading = true);
    
    final messenger = ScaffoldMessenger.of(context); 
    final navigator = Navigator.of(context); 
    
    try {
      var allUsersQuery = await FirebaseFirestore.instance.collection('users').where('role', isEqualTo: role).get();
      int nextNum = 1;
      if (allUsersQuery.docs.isNotEmpty) {
        int maxId = 0;
        for (var doc in allUsersQuery.docs) {
          String cid = doc.data()['customId'] ?? '';
          if (cid.length > 1) {
            int? idNum = int.tryParse(cid.substring(1));
            if (idNum != null && idNum > maxId) maxId = idNum;
          }
        }
        nextNum = maxId + 1;
      }
      String customId = "${role == 'client' ? 'C' : 'T'}${nextNum.toString().padLeft(3, '0')}";
      String email = "$customId@gym.com"; 

      FirebaseApp secondaryApp = await Firebase.initializeApp(name: 'SecondaryApp', options: Firebase.app().options);
      String uid = "";
      try {
        UserCredential cred = await FirebaseAuth.instanceFor(app: secondaryApp).createUserWithEmailAndPassword(email: email, password: passCtrl.text);
        uid = cred.user!.uid; 
      } on FirebaseAuthException catch (e) {
        await secondaryApp.delete();
        messenger.showSnackBar(SnackBar(content: Text(e.code == 'email-already-in-use' ? "$email is stuck in Auth! Delete in Firebase." : "Error: ${e.message}"), backgroundColor: Colors.red));
        if (mounted) setState(() => isLoading = false);
        return; 
      }
      await secondaryApp.delete(); 

      await FirebaseFirestore.instance.collection('users').add({
        'uid': uid, 'name': nameCtrl.text, 'phone': phoneCtrl.text, 'email': email, 'role': role, 'customId': customId, 'password': passCtrl.text,
        'assignedTrainerId': role == 'client' ? selectedTrainerId : null, 'feeStatus': role == 'client' ? 'Unpaid' : null, 'feeAmount': role == 'client' ? feeCtrl.text : null,
        'joinDate': role == 'client' ? Timestamp.fromDate(_joinDate!) : FieldValue.serverTimestamp(), 'expireDate': role == 'client' ? Timestamp.fromDate(_expireDate!) : null,
        'createdAt': FieldValue.serverTimestamp(),
      });
      navigator.pop(); 
      messenger.showSnackBar(SnackBar(content: Text("Created $email"), backgroundColor: Colors.green));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text("Error: $e"), backgroundColor: Colors.red));
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(title: const Text("ADD NEW MEMBER"), backgroundColor: Colors.black),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text("Create Account", style: TextStyle(color: Colors.redAccent, fontSize: 24, fontWeight: FontWeight.bold)),
              const SizedBox(height: 30),
              const Text("Select Role", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12), decoration: BoxDecoration(color: const Color(0xFF2C2C2C), borderRadius: BorderRadius.circular(10)),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: role, dropdownColor: const Color(0xFF2C2C2C), style: const TextStyle(color: Colors.white), isExpanded: true,
                    items: ['client', 'trainer'].map((r) => DropdownMenuItem(value: r, child: Text(r.toUpperCase()))).toList(),
                    onChanged: (v) => setState(() => role = v!),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              TextField(controller: nameCtrl, style: const TextStyle(color: Colors.white), decoration: _inputDec("Full Name", icon: Icons.person)),
              const SizedBox(height: 20),
              TextField(controller: phoneCtrl, keyboardType: TextInputType.phone, style: const TextStyle(color: Colors.white), decoration: _inputDec("Mobile Number", icon: Icons.phone)),
              const SizedBox(height: 20),
              TextField(controller: passCtrl, style: const TextStyle(color: Colors.white), decoration: _inputDec("Password", icon: Icons.lock)),
              const SizedBox(height: 20),

              if (role == 'client') ...[
                Row(
                  children: [
                    Expanded(child: GestureDetector(onTap: () => _pickDate(true), child: AbsorbPointer(child: TextField(controller: joinDateCtrl, style: const TextStyle(color: Colors.white), decoration: _inputDec("Join Date", icon: Icons.calendar_today))))),
                    const SizedBox(width: 12),
                    Expanded(child: GestureDetector(onTap: () => _pickDate(false), child: AbsorbPointer(child: TextField(controller: expireDateCtrl, style: const TextStyle(color: Colors.redAccent), decoration: _inputDec("Expire Date", icon: Icons.event_busy))))),
                  ],
                ),
                const SizedBox(height: 20),
                StreamBuilder(
                  stream: FirebaseFirestore.instance.collection('users').where('role', isEqualTo: 'trainer').snapshots(),
                  builder: (context, snapshot) {
                    if (!snapshot.hasData) return const LinearProgressIndicator(color: Colors.redAccent);
                    var trainers = snapshot.data!.docs;
                    return Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12), decoration: BoxDecoration(color: const Color(0xFF2C2C2C), borderRadius: BorderRadius.circular(10)),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          value: selectedTrainerId, hint: const Text("Assign Trainer", style: TextStyle(color: Colors.grey)), dropdownColor: const Color(0xFF2C2C2C), style: const TextStyle(color: Colors.white), isExpanded: true,
                          items: trainers.map((doc) => DropdownMenuItem(value: doc.id, child: Text(doc['name']))).toList(),
                          onChanged: (v) => setState(() => selectedTrainerId = v),
                        ),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 20),
                TextField(controller: feeCtrl, keyboardType: TextInputType.number, style: const TextStyle(color: Colors.white), decoration: _inputDec("Fee Amount (₹)", icon: Icons.currency_rupee)),
                const SizedBox(height: 20),
              ],
              SizedBox(
                width: double.infinity, height: 60, 
                child: ElevatedButton(
                  onPressed: isLoading ? null : _createUser,
                  style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                  child: isLoading ? const CircularProgressIndicator(color: Colors.white) : const Text("CREATE MEMBER", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
                ),
              ),
              const SizedBox(height: 150),
            ],
          ),
        ),
      ),
    );
  }
}

class GymQRCodesScreen extends StatelessWidget {
  const GymQRCodesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(title: const Text("GYM CHECK-IN QRs", style: TextStyle(fontWeight: FontWeight.bold)), backgroundColor: Colors.black, iconTheme: const IconThemeData(color: Colors.white)),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            const Text("Print these codes and place them at the gym entrance.", textAlign: TextAlign.center, style: TextStyle(color: Colors.grey, fontSize: 16)),
            const SizedBox(height: 30),
            Card(
              color: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(children: [const Text("CLIENT CHECK-IN", style: TextStyle(color: Colors.black, fontSize: 24, fontWeight: FontWeight.bold)), const SizedBox(height: 20), QrImageView(data: 'FITHUB_CLIENT_CHECKIN', version: QrVersions.auto, size: 250.0)]),
              ),
            ),
            const SizedBox(height: 40),
            Card(
              color: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(children: [const Text("TRAINER CHECK-IN", style: TextStyle(color: Colors.black, fontSize: 24, fontWeight: FontWeight.bold)), const SizedBox(height: 20), QrImageView(data: 'FITHUB_TRAINER_CHECKIN', version: QrVersions.auto, size: 250.0)]),
              ),
            ),
            const SizedBox(height: 50),
          ],
        ),
      ),
    );
  }
}

class FeeDetailsScreen extends StatefulWidget {
  final String status;
  const FeeDetailsScreen({super.key, required this.status});
  @override
  State<FeeDetailsScreen> createState() => _FeeDetailsScreenState();
}

class _FeeDetailsScreenState extends State<FeeDetailsScreen> {
  int selectedMonth = DateTime.now().month;
  int selectedYear = DateTime.now().year;
  final List<String> months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  final List<int> years = List.generate(6, (index) => 2025 + index);

  @override
  Widget build(BuildContext context) {
    bool isPaid = widget.status == 'Paid';
    Color themeColor = isPaid ? Colors.green : Colors.red;

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(title: Text("${widget.status.toUpperCase()} LIST"), backgroundColor: Colors.black, iconTheme: const IconThemeData(color: Colors.white)),
      body: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(16), color: const Color(0xFF1E1E1E),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _buildDropdown<int>(value: selectedMonth, items: List.generate(12, (index) => index + 1), labels: months, onChanged: (v) => setState(() => selectedMonth = v!)),
                const Text("-", style: TextStyle(color: Colors.grey, fontSize: 20)),
                _buildDropdown<int>(value: selectedYear, items: years, labels: years.map((e) => e.toString()).toList(), onChanged: (v) => setState(() => selectedYear = v!)),
              ],
            ),
          ),
          Expanded(
            child: StreamBuilder(
              stream: FirebaseFirestore.instance.collection('users').where('role', isEqualTo: 'client').where('feeStatus', isEqualTo: widget.status).snapshots(),
              builder: (context, snapshot) {
                if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
                var filteredDocs = snapshot.data!.docs.where((doc) {
                  Timestamp? ts = doc.data()['joinDate'] ?? doc.data()['createdAt'];
                  if (ts == null) return false;
                  DateTime date = ts.toDate();
                  return date.month == selectedMonth && date.year == selectedYear;
                }).toList();
                if (filteredDocs.isEmpty) return const Center(child: Text("No clients found", style: TextStyle(color: Colors.grey)));

                return ListView.builder(
                  padding: const EdgeInsets.all(16), itemCount: filteredDocs.length,
                  itemBuilder: (context, index) {
                    var data = filteredDocs[index].data();
                    return Card(
                      color: const Color(0xFF1E1E1E), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: themeColor.withAlpha(100))),
                      child: ListTile(
                        leading: CircleAvatar(backgroundColor: themeColor.withAlpha(50), child: Icon(isPaid ? Icons.check : Icons.priority_high, color: themeColor)),
                        title: Text(data['name'], style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                        subtitle: Text("ID: ${data['customId']}", style: const TextStyle(color: Colors.grey)),
                        trailing: Text("₹${data['feeAmount'] ?? '0'}", style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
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
  }

  Widget _buildDropdown<T>({required T value, required List<T> items, required List<String> labels, required ValueChanged<T?> onChanged}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12), decoration: BoxDecoration(color: const Color(0xFF2C2C2C), borderRadius: BorderRadius.circular(8)),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<T>(
          value: value, dropdownColor: const Color(0xFF2C2C2C), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
          icon: const Icon(Icons.arrow_drop_down, color: Colors.redAccent),
          items: List.generate(items.length, (index) => DropdownMenuItem(value: items[index], child: Text(labels[index]))),
          onChanged: onChanged,
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// NEW: TRAINER ATTENDANCE HISTORY SCREEN
// ---------------------------------------------------------------------------
class TrainerAttendanceHistoryScreen extends StatefulWidget {
  final String trainerId;
  final String trainerName;

  const TrainerAttendanceHistoryScreen({super.key, required this.trainerId, required this.trainerName});

  @override
  State<TrainerAttendanceHistoryScreen> createState() => _TrainerAttendanceHistoryScreenState();
}

class _TrainerAttendanceHistoryScreenState extends State<TrainerAttendanceHistoryScreen> {
  DateTime _focusedDay = DateTime.now();
  DateTime _selectedDay = DateTime.now();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: Text("${widget.trainerName}'s Attendance", style: const TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: Colors.black,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: SingleChildScrollView(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(16.0),
              child: Card(
                color: const Color(0xFF1E1E1E),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                child: Padding(
                  padding: const EdgeInsets.all(8.0),
                  child: StreamBuilder<QuerySnapshot>(
                    stream: FirebaseFirestore.instance.collection('users').doc(widget.trainerId).collection('daily_logs').snapshots(),
                    builder: (context, snapshot) {
                      Map<String, Map<String, dynamic>> logsMap = {};
                      if (snapshot.hasData) {
                        for (var doc in snapshot.data!.docs) {
                          logsMap[doc.id] = doc.data() as Map<String, dynamic>;
                        }
                      }

                      return TableCalendar<dynamic>(
                        firstDay: DateTime.utc(2020, 1, 1),
                        lastDay: DateTime.utc(2030, 12, 31),
                        focusedDay: _focusedDay,
                        selectedDayPredicate: (day) => isSameDay(_selectedDay, day),
                        onDaySelected: (selectedDay, focusedDay) {
                          setState(() {
                            _selectedDay = selectedDay;
                            _focusedDay = focusedDay;
                          });
                        },
                        calendarFormat: CalendarFormat.month,
                        headerStyle: const HeaderStyle(
                          formatButtonVisible: false,
                          titleCentered: true,
                          titleTextStyle: TextStyle(color: Colors.white),
                          leftChevronIcon: Icon(Icons.chevron_left, color: Colors.white),
                          rightChevronIcon: Icon(Icons.chevron_right, color: Colors.white),
                        ),
                        daysOfWeekStyle: const DaysOfWeekStyle(
                          weekdayStyle: TextStyle(color: Colors.grey),
                          weekendStyle: TextStyle(color: Colors.orangeAccent),
                        ),
                        calendarStyle: CalendarStyle(
                          defaultTextStyle: const TextStyle(color: Colors.white),
                          weekendTextStyle: const TextStyle(color: Colors.white70),
                          outsideTextStyle: const TextStyle(color: Colors.white24),
                          todayDecoration: BoxDecoration(color: Colors.white.withAlpha(20), shape: BoxShape.circle),
                          selectedDecoration: const BoxDecoration(color: Colors.redAccent, shape: BoxShape.circle),
                        ),
                        calendarBuilders: CalendarBuilders(
                          markerBuilder: (context, date, events) {
                            String dateStr = DateFormat('yyyy-MM-dd').format(date);
                            if (logsMap.containsKey(dateStr) && logsMap[dateStr]!['attended'] == true) {
                              return Positioned(
                                bottom: 4,
                                child: Container(
                                  width: 6,
                                  height: 6,
                                  decoration: const BoxDecoration(color: Colors.greenAccent, shape: BoxShape.circle),
                                ),
                              );
                            }
                            return null;
                          },
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
            const SizedBox(height: 20),
            StreamBuilder<DocumentSnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('users')
                  .doc(widget.trainerId)
                  .collection('daily_logs')
                  .doc(DateFormat('yyyy-MM-dd').format(_selectedDay))
                  .snapshots(),
              builder: (context, snapshot) {
                bool attended = false;
                if (snapshot.hasData && snapshot.data!.exists) {
                  attended = (snapshot.data!.data() as Map<String, dynamic>?)?['attended'] ?? false;
                }

                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1E1E1E),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: attended ? Colors.green.withAlpha(50) : Colors.white10),
                    ),
                    child: Column(
                      children: [
                        Text(
                          DateFormat('EEEE, MMM dd, yyyy').format(_selectedDay),
                          style: const TextStyle(color: Colors.grey),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              attended ? Icons.check_circle : Icons.cancel,
                              color: attended ? Colors.greenAccent : Colors.grey,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              attended ? "PRESENT" : "ABSENT / NOT TRACKED",
                              style: TextStyle(
                                color: attended ? Colors.greenAccent : Colors.grey,
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
