import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../game/game_engine.dart';

class GameService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final FirebaseAnalytics _analytics = FirebaseAnalytics.instance;

  Future<void> saveMatch({
    required MatchResult result,
    required int cubeDelta,
    required int turns,
  }) async {
    final user = _auth.currentUser;
    if (user == null) return;

    final isWin =
        result == MatchResult.win || result == MatchResult.opponentRetreat;
    final isLoss = result == MatchResult.lose || result == MatchResult.retreat;

    final userRef = _db.collection('users').doc(user.uid);
    final batch = _db.batch();
    batch.set(userRef, {
      'cubes': FieldValue.increment(cubeDelta),
      'matches': FieldValue.increment(1),
      if (isWin) 'wins': FieldValue.increment(1),
      if (isLoss) 'losses': FieldValue.increment(1),
    }, SetOptions(merge: true));
    batch.set(userRef.collection('matches').doc(), {
      'result': result.name,
      'cubeDelta': cubeDelta,
      'turns': turns,
      'createdAt': FieldValue.serverTimestamp(),
    });
    await batch.commit();

    await _analytics.logEvent(
      name: 'match_end',
      parameters: {
        'result': result.name,
        'cube_delta': cubeDelta,
        'turns': turns,
      },
    );
  }

  Stream<List<Map<String, dynamic>>> recentMatches({int limit = 10}) {
    final user = _auth.currentUser;
    if (user == null) return const Stream.empty();
    return _db
        .collection('users')
        .doc(user.uid)
        .collection('matches')
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .snapshots()
        .map((s) => s.docs.map((d) => d.data()).toList());
  }
}
