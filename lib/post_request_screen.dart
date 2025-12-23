import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'ride_suggestions_screen.dart'; // ✅ Make sure this file exists
import 'ride_service.dart';


class PostRequestScreen extends StatefulWidget {
  const PostRequestScreen({super.key});

  @override
  State<PostRequestScreen> createState() => _PostRequestScreenState();
}

class _PostRequestScreenState extends State<PostRequestScreen> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController originController = TextEditingController();
  final TextEditingController destinationController = TextEditingController();
  final TextEditingController timeController = TextEditingController();
  final TextEditingController peopleController = TextEditingController();
  final TextEditingController noteController = TextEditingController();

  Future<void> _postRequest() async {
    if (_formKey.currentState!.validate()) {
      final user = FirebaseAuth.instance.currentUser;

      await FirebaseFirestore.instance.collection('rideRequests').add({
        'userId': user?.uid,
        'origin': originController.text.trim(),
        'destination': destinationController.text.trim(),
        'time': timeController.text.trim(),
        'people': peopleController.text.trim(),
        'note': noteController.text.trim(),
        'createdAt': FieldValue.serverTimestamp(),
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("✅ Ride request posted successfully!")),
      );

      // ✅ After posting, redirect to suggestions screen
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => RideSuggestionsScreen(
            origin: originController.text.trim(),
            destination: destinationController.text.trim(),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Request a Ride"),
        backgroundColor: Colors.teal,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            children: [
              // 🛣️ From
              TextFormField(
                controller: originController,
                decoration: const InputDecoration(labelText: "From"),
                validator: (val) => val!.isEmpty ? "Enter origin" : null,
              ),
              const SizedBox(height: 10),

              // 🛣️ To
              TextFormField(
                controller: destinationController,
                decoration: const InputDecoration(labelText: "To"),
                validator: (val) => val!.isEmpty ? "Enter destination" : null,
              ),
              const SizedBox(height: 10),

              // ⏰ Time
              TextFormField(
                controller: timeController,
                decoration: const InputDecoration(labelText: "Time"),
              ),
              const SizedBox(height: 10),

              // 👥 People
              TextFormField(
                controller: peopleController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: "Number of People"),
              ),
              const SizedBox(height: 10),

              // 📝 Note
              TextFormField(
                controller: noteController,
                maxLines: 3,
                decoration: const InputDecoration(labelText: "Note or Message"),
              ),
              const SizedBox(height: 30),

              // 📤 Button
              ElevatedButton(
                onPressed: _postRequest,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.teal,
                  padding: const EdgeInsets.symmetric(
                      horizontal: 80, vertical: 15),
                ),
                child: const Text(
                  "Post Request",
                  style: TextStyle(fontSize: 18),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
