import 'package:flutter/material.dart';

import '../services/auth_service.dart';
import '../services/game_service.dart';
import 'game_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _auth = AuthService();
  final _games = GameService();
  late Future<Map<String, dynamic>> _me;

  @override
  void initState() {
    super.initState();
    _me = _auth.getMe();
  }

  void _refresh() => setState(() => _me = _auth.getMe());

  Future<void> _play() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const GameScreen()),
    );
    if (mounted) _refresh();
  }

  Future<void> _editName(String current) async {
    final ctrl = TextEditingController(text: current);
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Нэр солих'),
        content: TextField(controller: ctrl, autofocus: true),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Болих'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: const Text('Хадгалах'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (name == null || name.isEmpty) return;
    try {
      await _auth.updateName(name);
      _refresh();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  void _showRules() {
    showDialog<void>(
      context: context,
      builder: (_) => const AlertDialog(
        title: Text('Хэрхэн тоглох'),
        content: SingleChildScrollView(
          child: Text(
            '• 3 газар, 6 тойрог. Тойрог бүрт энерги = тойргийн дугаар.\n'
            '• Картаа дээш чирж эсвэл дараад газар дээр дарж тавина.\n'
            '• Тавьсан картаа дахин дарвал гарт буцна.\n'
            '• "Дуусгах" дарахад хоёр талын карт илэрнэ.\n'
            '• Газар бүрт хамгийн ихдээ 4 карт.\n'
            '• 3 газрын 2-т нь хүч ихтэй бол хожно.\n\n'
            '🧊 Куб: бооцоо 1-ээс эхэлнэ. SNAP дарвал 2 дахин, '
            'тоглолт дуусахад дахин 2 дахин нэмэгдэнэ. '
            'Ялагдах гэж байвал эрт ухарч, алдагдлаа багасгаарай.\n\n'
            '✨ — тусгай чадвартай карт. Картыг удаан дарж дэлгэрэнгүйг харна.',
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'CARD CLASH',
          style: TextStyle(fontWeight: FontWeight.w900),
        ),
        actions: [
          IconButton(
            onPressed: _showRules,
            icon: const Icon(Icons.help_outline),
          ),
          IconButton(onPressed: _auth.logout, icon: const Icon(Icons.logout)),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async => _refresh(),
        child: FutureBuilder<Map<String, dynamic>>(
          future: _me,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snap.hasError) {
              return Center(child: Text('Алдаа: ${snap.error}'));
            }
            final me = snap.data!;
            final name = me['name'] as String;
            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      radius: 28,
                      child: Text(
                        name.isNotEmpty ? name[0].toUpperCase() : '?',
                        style: const TextStyle(fontSize: 24),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            name,
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            me['email'] as String,
                            style: const TextStyle(color: Colors.white60),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => _editName(name),
                      icon: const Icon(Icons.edit),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    _stat('🧊', 'Куб', me['cubes']),
                    _stat('🏆', 'Ялалт', me['wins']),
                    _stat('💀', 'Ялагдал', me['losses']),
                  ],
                ),
                const SizedBox(height: 24),
                SizedBox(
                  height: 64,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.orange.shade700,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    onPressed: _play,
                    icon: const Icon(Icons.play_arrow_rounded, size: 32),
                    label: const Text(
                      'ТОГЛОХ',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 2,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                const Text(
                  'Сүүлийн тоглолтууд',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                StreamBuilder<List<Map<String, dynamic>>>(
                  stream: _games.recentMatches(),
                  builder: (context, s) {
                    final list = s.data ?? [];
                    if (list.isEmpty) {
                      return const Padding(
                        padding: EdgeInsets.all(16),
                        child: Text(
                          'Одоохондоо тоглолт алга.',
                          style: TextStyle(color: Colors.white54),
                        ),
                      );
                    }
                    return Column(children: list.map(_matchTile).toList());
                  },
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _stat(String emoji, String label, dynamic value) {
    return Expanded(
      child: Card(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14),
          child: Column(
            children: [
              Text(emoji, style: const TextStyle(fontSize: 24)),
              Text(
                '$value',
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Text(label, style: const TextStyle(color: Colors.white60)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _matchTile(Map<String, dynamic> m) {
    final r = m['result'] as String? ?? '';
    final delta = (m['cubeDelta'] as num?)?.toInt() ?? 0;
    final label = switch (r) {
      'win' => '🏆 Ялалт',
      'opponentRetreat' => '🏆 Өрсөлдөгч ухарсан',
      'lose' => '💀 Ялагдал',
      'retreat' => '🏳️ Ухарсан',
      _ => '🤝 Тэнцээ',
    };
    return Card(
      child: ListTile(
        title: Text(label),
        subtitle: Text('${m['turns'] ?? '-'} тойрог'),
        trailing: Text(
          '${delta > 0 ? '+' : ''}$delta 🧊',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: delta > 0
                ? Colors.greenAccent
                : delta < 0
                ? Colors.redAccent
                : Colors.white70,
          ),
        ),
      ),
    );
  }
}
