import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'main.dart' show ConductorHomePage;
import 'login_preferences.dart';

import 'package:firebase_core/firebase_core.dart';

class ConductorLoginPage extends StatefulWidget {
  const ConductorLoginPage({super.key});

  @override
  State<ConductorLoginPage> createState() => _ConductorLoginPageState();
}

class _ConductorLoginPageState extends State<ConductorLoginPage> {
  final emailController = TextEditingController();
  final passwordController = TextEditingController();

  bool isLoading = false;
  bool _hidePassword = true;
  bool _rememberMe = false;
  bool _loadingPreference = true;
  String? _preferenceError;

  @override
  void initState() {
    super.initState();
    _restoreLoginChoice();
  }

  Future<void> _restoreLoginChoice() async {
    try {
      final choice = await LoginPreferences.load();
      if (!mounted) return;
      setState(() {
        _rememberMe = choice.remember;
        if (emailController.text.isEmpty) emailController.text = choice.email;
        _loadingPreference = false;
      });
      if (choice.remember &&
          Firebase.apps.isNotEmpty &&
          FirebaseAuth.instance.currentUser != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(builder: (_) => const ConductorHomePage()),
          );
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _loadingPreference = false;
          _preferenceError = 'Could not load saved login settings.';
        });
      }
    }
  }

  Future<void> signInConductor() async {
    final email = emailController.text.trim();
    final password = passwordController.text;

    if (email.isEmpty || password.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter email and password.')),
      );
      return;
    }

    if (isLoading || _loadingPreference) return;

    setState(() {
      isLoading = true;
    });

    try {
      // Step 1: Firebase Authentication
      final credential = await FirebaseAuth.instance.signInWithEmailAndPassword(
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
        throw Exception('Your conductor account is not approved yet.');
      }

      try {
        await LoginPreferences(remember: _rememberMe, email: email).save();
      } catch (_) {
        await FirebaseAuth.instance.signOut();
        rethrow;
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
          content: Text('Welcome $conductorName! Bus: $busNumber'),
          backgroundColor: Colors.green,
        ),
      );

      // Open the conductor dashboard after Firestore approval.
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (context) => const ConductorHomePage()),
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
        SnackBar(content: Text(message), backgroundColor: Colors.red),
      );
    } on FirebaseException catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Firestore error: ${e.message ?? e.code}'),
          backgroundColor: Colors.red,
        ),
      );
    } catch (e) {
      if (!mounted) return;

      final message = e.toString().replaceFirst('Exception: ', '');

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message), backgroundColor: Colors.red),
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
    final enabled = !isLoading && !_loadingPreference;
    return Scaffold(
      appBar: AppBar(title: const Text('Bus Eka')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: AutofillGroup(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 24),
                    Center(
                      child: Container(
                        width: 96,
                        height: 96,
                        decoration: BoxDecoration(
                          color: Colors.green.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(24),
                        ),
                        child: const Icon(
                          Icons.directions_bus_outlined,
                          size: 56,
                          color: Colors.green,
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                    Text(
                      'Conductor Sign In',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Manage your trip. Share your bus location.',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodyLarge,
                    ),
                    const SizedBox(height: 32),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              'Email',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            const SizedBox(height: 8),
                            Semantics(
                              label: 'Email',
                              child: TextField(
                                controller: emailController,
                                enabled: enabled,
                                keyboardType: TextInputType.emailAddress,
                                textInputAction: TextInputAction.next,
                                autofillHints: const [AutofillHints.username],
                                autocorrect: false,
                                decoration: const InputDecoration(
                                  hintText: 'you@example.com',
                                  prefixIcon: Icon(Icons.email_outlined),
                                ),
                              ),
                            ),
                            const SizedBox(height: 20),
                            Text(
                              'Password',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            const SizedBox(height: 8),
                            Semantics(
                              label: 'Password',
                              child: TextField(
                                controller: passwordController,
                                enabled: enabled,
                                obscureText: _hidePassword,
                                textInputAction: TextInputAction.done,
                                autofillHints: const [AutofillHints.password],
                                autocorrect: false,
                                enableSuggestions: false,
                                onSubmitted: (_) {
                                  if (enabled) signInConductor();
                                },
                                decoration: InputDecoration(
                                  hintText: 'Password',
                                  prefixIcon: const Icon(Icons.lock_outline),
                                  suffixIcon: IconButton(
                                    tooltip: _hidePassword
                                        ? 'Show password'
                                        : 'Hide password',
                                    onPressed: enabled
                                        ? () => setState(
                                            () =>
                                                _hidePassword = !_hidePassword,
                                          )
                                        : null,
                                    icon: Icon(
                                      _hidePassword
                                          ? Icons.visibility_outlined
                                          : Icons.visibility_off_outlined,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 8),
                            CheckboxListTile(
                              contentPadding: EdgeInsets.zero,
                              controlAffinity: ListTileControlAffinity.leading,
                              activeColor: Colors.green,
                              title: const Text('Remember me'),
                              subtitle: const Text(
                                'Keep me signed in on this phone',
                              ),
                              value: _rememberMe,
                              onChanged: enabled
                                  ? (value) => setState(
                                      () => _rememberMe = value ?? false,
                                    )
                                  : null,
                            ),
                            if (_preferenceError != null)
                              Text(_preferenceError!),
                            const SizedBox(height: 16),
                            ElevatedButton.icon(
                              onPressed: enabled ? signInConductor : null,
                              icon: isLoading
                                  ? const SizedBox(
                                      width: 22,
                                      height: 22,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                        semanticsLabel: 'Signing in',
                                      ),
                                    )
                                  : const Icon(Icons.login),
                              label: Text(
                                isLoading ? 'Signing in...' : 'Sign In',
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Approved conductor accounts only.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
