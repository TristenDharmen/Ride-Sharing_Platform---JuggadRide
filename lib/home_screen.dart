import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'ride_feed_screen.dart';
import 'ride_requests_screen.dart';
import 'ride_history_screen.dart';
import 'safety_screen.dart';
import 'social_feed_screen.dart';
import 'post_ride_screen.dart';
import 'phone_auth.dart';
import 'edit_profile_screen.dart';
import 'chat_list_screen.dart';
import 'admin_sos_list_screen.dart';
import 'emergency_contacts_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  int _selectedIndex = 0;

  String _name = "User";
  String _phone = "";
  bool _isVerified = false; // ✅ VERIFIED FLAG

  final List<Widget> _screens = const [
    RideFeedScreen(),
    RideRequestsScreen(),
    SafetyScreen(),
    RideHistoryScreen(),
    SocialFeedScreen(),
  ];

  final List<String> _titles = const [
    'JuggadRide',
    'Ride Requests',
    'SOS',
    'Ride History',
    'Community',
  ];

  @override
  void initState() {
    super.initState();
    _loadUser();
  }

  // ================= LOAD USER =================
  Future<void> _loadUser() async {
    final user = _auth.currentUser;
    if (user == null) return;

    _phone = user.phoneNumber ?? '';

    final doc = await _firestore.collection('users').doc(user.uid).get();
    if (doc.exists) {
      final data = doc.data()!;
      _name = (data['name'] != null && data['name'].toString().isNotEmpty)
          ? data['name']
          : "User";

      // ✅ READ VERIFIED STATUS
      _isVerified = data['aadhaarVerified'] == true;
    }

    if (mounted) setState(() {});
  }

  // ================= SIGN OUT =================
  Future<void> _signOut() async {
    await _auth.signOut();
    if (!mounted) return;

    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const PhoneAuthScreen()),
          (_) => false,
    );
  }

  // ================= UI =================
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // ---------------- APP BAR ----------------
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        elevation: 0,
        title: Text(
          _titles[_selectedIndex],
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        leading: Builder(
          builder: (context) => IconButton(
            icon: const Icon(Icons.menu),
            onPressed: () => Scaffold.of(context).openDrawer(),
          ),
        ),
        actions: [
          if (_selectedIndex == 0)
            IconButton(
              icon: const Icon(Icons.add_circle, size: 34),
              tooltip: 'Post Ride',
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const PostRideScreen()),
                );
              },
            ),
        ],
      ),

      // ---------------- DRAWER ----------------
      drawer: Drawer(
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            UserAccountsDrawerHeader(
              decoration: const BoxDecoration(color: Colors.black),

              // ✅ NAME + VERIFIED TICK
              accountName: Row(
                children: [
                  Text(
                    _name,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(width: 6),
                  if (_isVerified)
                    const Icon(
                      Icons.verified,
                      color: Colors.greenAccent,
                      size: 18,
                    ),
                ],
              ),

              accountEmail: Text(
                _phone,
                style: const TextStyle(color: Colors.white70),
              ),
              currentAccountPicture: FutureBuilder<DocumentSnapshot>(
                future: FirebaseFirestore.instance
                    .collection('users')
                    .doc(FirebaseAuth.instance.currentUser!.uid)
                    .get(),
                builder: (context, snapshot) {
                  if (!snapshot.hasData) {
                    return const CircleAvatar(
                      backgroundColor: Colors.white,
                      child: Icon(Icons.person, color: Colors.black, size: 36),
                    );
                  }

                  final data = snapshot.data!.data() as Map<String, dynamic>;
                  final imageUrl = data['profileImageUrl'];

                  return CircleAvatar(
                    backgroundColor: Colors.white,
                    backgroundImage:
                    imageUrl != null ? NetworkImage(imageUrl) : null,
                    child: imageUrl == null
                        ? const Icon(Icons.person, color: Colors.black, size: 36)
                        : null,
                  );
                },
              ),

            ),

            _drawerItem(Icons.chat, 'Chats', () {
              Navigator.pop(context);
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const ChatListScreen()),
              );
            }),

            _drawerItem(Icons.person, 'Profile', () {
              Navigator.pop(context);
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const EditProfileScreen()),
              );
            }),

            _drawerItem(Icons.admin_panel_settings, 'Admin SOS', () {
              Navigator.pop(context);
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const AdminSOSListScreen(),
                ),
              );
            }),

            _drawerItem(Icons.contacts, 'Emergency Contacts', () {
              Navigator.pop(context);
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const EmergencyContactsScreen(),
                ),
              );
            }),

            _drawerItem(Icons.info_outline, 'App details', () {
              Navigator.pop(context);
              showAboutDialog(
                context: context,
                applicationName: 'JuggadRide',
                applicationVersion: '1.0.0',
                children: const [
                  Text(
                    'Community ride-sharing app.\nReduce travel cost & share rides.',
                  ),
                ],
              );
            }),

            const Divider(),

            ListTile(
              leading: const Icon(Icons.logout, color: Colors.red),
              title: const Text('Sign out'),
              onTap: _signOut,
            ),
          ],
        ),
      ),

      body: _screens[_selectedIndex],

      floatingActionButton: null,

      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _selectedIndex,
        onTap: (i) => setState(() => _selectedIndex = i),
        type: BottomNavigationBarType.fixed,
        selectedItemColor: Colors.black,
        unselectedItemColor: Colors.grey,
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.home), label: 'Feed'),
          BottomNavigationBarItem(icon: Icon(Icons.inbox), label: 'Requests'),
          BottomNavigationBarItem(icon: Icon(Icons.shield), label: 'SOS'),
          BottomNavigationBarItem(icon: Icon(Icons.history), label: 'History'),
          BottomNavigationBarItem(icon: Icon(Icons.group), label: 'Community'),
        ],
      ),
    );
  }

  Widget _drawerItem(IconData icon, String title, VoidCallback onTap) {
    return ListTile(
      leading: Icon(icon, color: Colors.black),
      title: Text(title),
      onTap: onTap,
    );
  }
}
