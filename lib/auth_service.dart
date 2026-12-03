import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_auth/firebase_auth.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final FirebaseAnalytics _analytics = FirebaseAnalytics.instance;

  Future<void> register(String name, String email, String password) async {
    try {
      final cred = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );
      final uid = cred.user!.uid;

      await cred.user!.updateDisplayName(name);
      await _db.collection('users').doc(uid).set({
        'name': name,
        'email': email,
        'photoUrl': '',
        'createdAt': FieldValue.serverTimestamp(),
      });
      await _analytics.logSignUp(signUpMethod: 'email_password');
    } on FirebaseAuthException catch (e) {
      throw Exception(e.message ?? 'Бүртгүүлэхэд алдаа гарлаа');
    }
  }

  Future<void> login(String email, String password) async {
    try {
      await _auth.signInWithEmailAndPassword(email: email, password: password);
      await _analytics.logLogin(loginMethod: 'email_password');
    } on FirebaseAuthException catch (e) {
      throw Exception(e.message ?? 'Нэвтрэхэд алдаа гарлаа');
    }
  }

  Future<Map<String, dynamic>> getMe() async {
    final user = _auth.currentUser;
    if (user == null) {
      throw Exception('Нэвтрээгүй байна');
    }

    final doc = await _db.collection('users').doc(user.uid).get();
    final data = doc.data() ?? {};

    return {
      'name': data['name'] ?? user.displayName ?? 'Хэрэглэгч',
      'email': data['email'] ?? user.email ?? '',
      'photoUrl': data['photoUrl'] ?? '',
    };
  }

  Future<void> updateName(String name) async {
    final user = _auth.currentUser;
    if (user == null) {
      throw Exception('Нэвтрээгүй байна');
    }

    await user.updateDisplayName(name);
    await _db.collection('users').doc(user.uid).set({
      'name': name,
    }, SetOptions(merge: true));
  }

  Future<bool> isLoggedIn() async {
    return _auth.currentUser != null;
  }

  Future<void> logout() async {
    await _auth.signOut();
  }
}
