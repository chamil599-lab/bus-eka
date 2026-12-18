
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'main.dart' show ConductorHomePage;

class ConductorLoginPage extends StatefulWidget {
  const ConductorLoginPage({super.key});

  @override
  State<ConductorLoginPage> createState() =>
      _ConductorLoginPageState();
}

class _ConductorLoginPageState
    extends State<ConductorLoginPage> {
  final emailController = TextEditingController();
  final passwordController = TextEditingController();

  bool isLoading = false;

  Future<void> signInConductor() async {
    final email = emailController.text.trim();
    final password = passwordController.text;

    if (email.isEmpty || password.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter email and password.'),
        ),
      );
      return;
    }

    if (isLoading) return;

    setState(() {
      isLoading = true;
    });

    try {
      // Step 1: Firebase Authentication
      final credential = await FirebaseAuth.instance
          .signInWithEmailAndPassword(
        email: email,
        password: password,
      );

      final user = credential.user;

      if (user == null) {
        throw Exception('Authentication failed.');
      }

      // Step 2: Retrieve conductor from Firestore
      final conductorDoc = await FirebaseFirestore.instance
          .collection('conductors')
          .doc(user.uid)
          .get();

      // Step 3: Check document exists
      if (!conductorDoc.exists) {
        await FirebaseAuth.instance.signOut();
        throw Exception(
          'Conductor record not found. Contact the administrator.',
        );
      }

      final data = conductorDoc.data();

      if (data == null) {
        await FirebaseAuth.instance.signOut();
        throw Exception('Conductor data is unavailable.');
      }

      // Step 4: Check approval
      if (data['approved'] != true) {
        await FirebaseAuth.instance.signOut();
        throw Exception(
          'Your conductor account is not approved yet.',
        );
      }

      // Step 5: Read conductor information
      final conductorName = data['name'] as String? ?? '';
      final busNumber = data['busNumber'] as String? ?? '';
      final routeId = data['routeId'] as String? ?? '';

      debugPrint('Conductor: $conductorName');
      debugPrint('Bus: $busNumber');
      debugPrint('Route: $routeId');

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Welcome $conductorName! Bus: $busNumber',
          ),
          backgroundColor: Colors.green,
        ),
      );

      // Open the conductor dashboard after Firestore approval.
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (context) => const ConductorHomePage(),
          ),
);

    } on FirebaseAuthException catch (e) {
      if (!mounted) return;

      String message = 'Unable to sign in. Please try again.';

      if (e.code == 'invalid-email') {
        message = 'Please enter a valid email address.';
      } else if (e.code == 'user-not-found' ||
          e.code == 'wrong-password' ||
          e.code == 'invalid-credential') {
        message = 'Invalid email or password.';
      } else if (e.code == 'too-many-requests') {
        message = 'Too many attempts. Please try again later.';
      } else if (e.code == 'network-request-failed') {
        message = 'Please check your internet connection.';
      } else if (e.code == 'user-disabled') {
        message = 'This account has been disabled.';
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: Colors.red,
        ),
      );
    } on FirebaseException catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Firestore error: ${e.message ?? e.code}',
          ),
          backgroundColor: Colors.red,
        ),
      );
    } catch (e) {
      if (!mounted) return;

      final message = e.toString().replaceFirst(
        'Exception: ',
        '',
      );

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          isLoading = false;
        });
      }
    }
  }

  @override
  void dispose() {
    emailController.dispose();
    passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Conductor Login'),
        backgroundColor: Colors.green,
        foregroundColor: Colors.white,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            const SizedBox(height: 40),

            const Icon(
              Icons.lock_outline,
              size: 75,
              color: Colors.green,
            ),

            const SizedBox(height: 25),

            const Text(
              'Conductor Sign In',
              style: TextStyle(
                fontSize: 25,
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 30),

            TextField(
              controller: emailController,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(
                labelText: 'Email',
                prefixIcon: Icon(Icons.email),
                border: OutlineInputBorder(),
              ),
            ),

            const SizedBox(height: 20),

            TextField(
              controller: passwordController,
              obscureText: true,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) {
                if (!isLoading) {
                  signInConductor();
                }
              },
              decoration: const InputDecoration(
                labelText: 'Password',
                prefixIcon: Icon(Icons.lock),
                border: OutlineInputBorder(),
              ),
            ),

            const SizedBox(height: 30),

            SizedBox(
              width: double.infinity,
              height: 55,
              child: ElevatedButton(
                onPressed: isLoading ? null : signInConductor,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.green,
                  foregroundColor: Colors.white,
                ),
                child: isLoading
                    ? const SizedBox(
                        height: 22,
                        width: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text(
                        'Sign In',
                        style: TextStyle(fontSize: 18),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
