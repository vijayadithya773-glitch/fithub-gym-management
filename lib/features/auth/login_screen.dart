import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

// --- CRITICAL IMPORTS: Link directly to your dashboards ---
import '../admin/admin_dashboard.dart';
import '../trainer/trainer_dashboard.dart';
import '../client/client_dashboard.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> with SingleTickerProviderStateMixin {
  final emailCont = TextEditingController();
  final passCont = TextEditingController();
  
  String selectedRole = "Admin"; 
  bool isLoading = false;
  late AnimationController _animController;
  late Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(vsync: this, duration: const Duration(seconds: 1));
    _fadeAnimation = CurvedAnimation(parent: _animController, curve: Curves.easeOut);
    _animController.forward();
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  Future<void> login() async {
    setState(() => isLoading = true);
    
    // Capture context tools before doing any internet work
    final navigator = Navigator.of(context);
    final scaffold = ScaffoldMessenger.of(context);

    try {
      // 1. Log in with Firebase
      await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: emailCont.text.trim(),
        password: passCont.text.trim(),
      );

      // 2. FORCE NAVIGATION (Directly opens the file)
      // This bypasses main.dart routes completely so it cannot crash.
      if (selectedRole == 'Admin') {
        navigator.pushReplacement(
          MaterialPageRoute(builder: (context) => const AdminDashboard())
        );
      } else if (selectedRole == 'Trainer') {
        navigator.pushReplacement(
          MaterialPageRoute(builder: (context) => const TrainerDashboard())
        );
      } else {
        navigator.pushReplacement(
          MaterialPageRoute(builder: (context) => const ClientDashboard())
        );
      }

    } catch (e) {
      // 3. Show error if login fails (e.g., wrong password)
      scaffold.showSnackBar(SnackBar(
        content: Text("Login Error: ${e.toString().split(']').last.trim()}"),
        backgroundColor: Colors.redAccent,
      ));
    }
    
    if (mounted) {
      setState(() => isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF000000), Color(0xFF1A0505)],
          ),
        ),
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: FadeTransition(
              opacity: _fadeAnimation,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: const Color(0x80FF5252), width: 2),
                      boxShadow: const [BoxShadow(color: Color(0x33FF5252), blurRadius: 20, spreadRadius: 5)],
                    ),
                    child: const Icon(Icons.fitness_center, size: 60, color: Colors.redAccent),
                  ),
                  const SizedBox(height: 20),
                  
                  Text("FITHUB", style: Theme.of(context).textTheme.headlineLarge?.copyWith(fontWeight: FontWeight.w900, color: Colors.white, letterSpacing: 2)),
                  Text("UNLEASH YOUR POTENTIAL", style: TextStyle(color: Colors.grey[400], letterSpacing: 1.5, fontSize: 12)),
                  const SizedBox(height: 40),

                  Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1E1E1E),
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: const [BoxShadow(color: Color(0x80000000), blurRadius: 15, offset: Offset(0, 5))],
                    ),
                    child: Column(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(color: const Color(0xFF2C2C2C), borderRadius: BorderRadius.circular(12)),
                          child: Row(
                            children: ["Admin", "Trainer", "Client"].map((role) {
                              bool isSelected = selectedRole == role;
                              return Expanded(
                                child: GestureDetector(
                                  onTap: () => setState(() => selectedRole = role),
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 200),
                                    alignment: Alignment.center,
                                    padding: const EdgeInsets.symmetric(vertical: 10),
                                    decoration: BoxDecoration(
                                      color: isSelected ? const Color(0xFFD50000) : Colors.transparent,
                                      borderRadius: BorderRadius.circular(10),
                                      boxShadow: isSelected ? const [BoxShadow(color: Color(0x66FF5252), blurRadius: 8)] : [],
                                    ),
                                    child: Text(role, style: TextStyle(color: isSelected ? Colors.white : Colors.grey, fontWeight: FontWeight.bold)),
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                        const SizedBox(height: 30),

                        TextField(
                          controller: emailCont,
                          style: const TextStyle(color: Colors.white),
                          decoration: const InputDecoration(prefixIcon: Icon(Icons.email_outlined, color: Colors.grey), hintText: "Email Address"),
                        ),
                        const SizedBox(height: 16),
                        TextField(
                          controller: passCont,
                          obscureText: true,
                          style: const TextStyle(color: Colors.white),
                          decoration: const InputDecoration(prefixIcon: Icon(Icons.lock_outline, color: Colors.grey), hintText: "Password"),
                        ),
                        const SizedBox(height: 30),

                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            onPressed: isLoading ? null : login,
                            child: isLoading
                                ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                                : Text("LOGIN AS ${selectedRole.toUpperCase()}", style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}