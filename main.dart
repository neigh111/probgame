import 'dart:math';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'firebase_options.dart';

// ─── 定数 ────────────────────────────────────────────────────────────────────
const int kGachaCost1 = 10; // 1回ガチャの銘石コスト
const int kGachaCost11 = 100; // 11連ガチャの銘石コスト

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '座右の銘じゃんけん',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.indigo),
        useMaterial3: true,
      ),
      home: const AuthGate(),
    );
  }
}

// ─── Auth ─────────────────────────────────────────────────────────────────────

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});
  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        return snapshot.hasData ? const HomePage() : const LoginPage();
      },
    );
  }
}

class LoginPage extends StatelessWidget {
  const LoginPage({super.key});

  Future<void> _signIn(BuildContext context) async {
    try {
      final cred = await FirebaseAuth.instance.signInWithPopup(
        GoogleAuthProvider(),
      );
      final user = cred.user;
      if (user == null) return;
      final ref = FirebaseFirestore.instance.collection('users').doc(user.uid);
      final doc = await ref.get();
      if (!doc.exists) {
        await ref.set({
          'uid': user.uid,
          'name': user.displayName ?? '名無し',
          'email': user.email,
          'photoUrl': user.photoURL,
          'motto': null,
          'coins': 10, // 初期銘石
          'createdAt': FieldValue.serverTimestamp(),
          'lastLoginAt': FieldValue.serverTimestamp(),
        });
      } else {
        await ref.update({'lastLoginAt': FieldValue.serverTimestamp()});
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('ログイン失敗: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.indigo.shade50,
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.menu_book, size: 80, color: Colors.indigo),
            const SizedBox(height: 16),
            const Text(
              '座右の銘じゃんけん',
              style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.bold,
                color: Colors.indigo,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'ことわざを集めて、自分だけの座右の銘を持とう',
              style: TextStyle(color: Colors.grey),
            ),
            const SizedBox(height: 48),
            ElevatedButton.icon(
              onPressed: () => _signIn(context),
              icon: const Icon(Icons.login),
              label: const Text('Googleでログイン'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.indigo,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 32,
                  vertical: 16,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─── Home ─────────────────────────────────────────────────────────────────────

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int _index = 0;
  final _pages = const [
    JankenPage(),
    GachaPage(),
    MyCardsPage(),
    ProfilePage(),
  ];

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.indigo,
        foregroundColor: Colors.white,
        title: const Text('座右の銘じゃんけん'),
        actions: [
          // 銘石残高を常時表示
          if (user != null)
            StreamBuilder<DocumentSnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('users')
                  .doc(user.uid)
                  .snapshots(),
              builder: (context, snap) {
                final coins =
                    (snap.data?.data() as Map<String, dynamic>?)?['coins'] ?? 0;
                return Padding(
                  padding: const EdgeInsets.only(right: 16),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.monetization_on,
                        color: Colors.amber,
                        size: 20,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '$coins 銘石',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                );
              },
            ),
        ],
      ),
      body: _pages[_index],
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _index,
        onTap: (i) => setState(() => _index = i),
        selectedItemColor: Colors.indigo,
        unselectedItemColor: Colors.grey,
        type: BottomNavigationBarType.fixed,
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.sports_kabaddi),
            label: 'じゃんけん',
          ),
          BottomNavigationBarItem(icon: Icon(Icons.auto_awesome), label: 'ガチャ'),
          BottomNavigationBarItem(icon: Icon(Icons.menu_book), label: '図鑑'),
          BottomNavigationBarItem(icon: Icon(Icons.person), label: 'プロフィール'),
        ],
      ),
    );
  }
}

// ─── Janken Page ──────────────────────────────────────────────────────────────

enum JankenHand { rock, scissors, paper }

extension JankenHandExt on JankenHand {
  String get emoji {
    switch (this) {
      case JankenHand.rock:
        return '✊';
      case JankenHand.scissors:
        return '✌️';
      case JankenHand.paper:
        return '🖐️';
    }
  }

  String get label {
    switch (this) {
      case JankenHand.rock:
        return 'グー';
      case JankenHand.scissors:
        return 'チョキ';
      case JankenHand.paper:
        return 'パー';
    }
  }
}

class JankenPage extends StatefulWidget {
  const JankenPage({super.key});
  @override
  State<JankenPage> createState() => _JankenPageState();
}

class _JankenPageState extends State<JankenPage> {
  JankenHand? _playerHand;
  JankenHand? _cpuHand;
  String _resultText = '';
  int _earnedCoins = 0;
  bool _isPlaying = false;

  // 勝敗判定
  int _judge(JankenHand player, JankenHand cpu) {
    if (player == cpu) return 0; // あいこ
    if ((player == JankenHand.rock && cpu == JankenHand.scissors) ||
        (player == JankenHand.scissors && cpu == JankenHand.paper) ||
        (player == JankenHand.paper && cpu == JankenHand.rock))
      return 1; // 勝ち
    return -1; // 負け
  }

  Future<void> _play(JankenHand playerHand) async {
    if (_isPlaying) return;
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    setState(() {
      _isPlaying = true;
      _playerHand = playerHand;
      _cpuHand = null;
      _resultText = '';
      _earnedCoins = 0;
    });

    // 少し待ってCPUの手を出す演出
    await Future.delayed(const Duration(milliseconds: 600));

    final cpuHand = JankenHand.values[Random().nextInt(3)];
    final result = _judge(playerHand, cpuHand);
    final coins = result == 1
        ? 3
        : result == 0
        ? 1
        : 0;
    final resultText = result == 1
        ? '🎉 勝ち！ +3銘石'
        : result == 0
        ? '🤝 あいこ！ +1銘石'
        : '😢 負け… +0銘石';

    // Firestoreに銘石を加算
    if (coins > 0) {
      await FirebaseFirestore.instance.collection('users').doc(user.uid).update(
        {'coins': FieldValue.increment(coins)},
      );
    }

    setState(() {
      _cpuHand = cpuHand;
      _resultText = resultText;
      _earnedCoins = coins;
      _isPlaying = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          const Text(
            'じゃんけんで銘石を稼ごう！',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Colors.indigo,
            ),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
            decoration: BoxDecoration(
              color: Colors.indigo.shade50,
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Text(
              '勝ち: +3銘石　あいこ: +1銘石　負け: +0銘石',
              style: TextStyle(color: Colors.grey, fontSize: 13),
            ),
          ),
          const SizedBox(height: 32),

          // 対戦エリア
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _HandDisplay(
                label: 'あなた',
                hand: _playerHand,
                color: Colors.indigo,
              ),
              const Text(
                'VS',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: Colors.grey,
                ),
              ),
              _HandDisplay(
                label: 'CPU',
                hand: _cpuHand,
                color: Colors.red,
                isLoading: _isPlaying,
              ),
            ],
          ),
          const SizedBox(height: 24),

          // 結果
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 300),
            child: _resultText.isEmpty
                ? const SizedBox(height: 48)
                : Container(
                    key: ValueKey(_resultText),
                    padding: const EdgeInsets.symmetric(
                      vertical: 12,
                      horizontal: 24,
                    ),
                    decoration: BoxDecoration(
                      color: _earnedCoins >= 3
                          ? Colors.green.shade50
                          : _earnedCoins == 1
                          ? Colors.orange.shade50
                          : Colors.red.shade50,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: _earnedCoins >= 3
                            ? Colors.green
                            : _earnedCoins == 1
                            ? Colors.orange
                            : Colors.red,
                      ),
                    ),
                    child: Text(
                      _resultText,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
          ),
          const SizedBox(height: 32),

          // 手を選ぶボタン
          const Text('手を選んでください', style: TextStyle(color: Colors.grey)),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: JankenHand.values.map((hand) {
              return ElevatedButton(
                onPressed: _isPlaying ? null : () => _play(hand),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.indigo,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 16,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: Column(
                  children: [
                    Text(hand.emoji, style: const TextStyle(fontSize: 32)),
                    Text(hand.label, style: const TextStyle(fontSize: 12)),
                  ],
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}

class _HandDisplay extends StatelessWidget {
  final String label;
  final JankenHand? hand;
  final Color color;
  final bool isLoading;
  const _HandDisplay({
    required this.label,
    required this.hand,
    required this.color,
    this.isLoading = false,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          label,
          style: TextStyle(color: color, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        Container(
          width: 80,
          height: 80,
          decoration: BoxDecoration(
            color: color.withOpacity(0.1),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: color, width: 2),
          ),
          child: Center(
            child: isLoading
                ? const CircularProgressIndicator()
                : Text(
                    hand?.emoji ?? '？',
                    style: const TextStyle(fontSize: 40),
                  ),
          ),
        ),
      ],
    );
  }
}

// ─── Gacha Service ────────────────────────────────────────────────────────────

class GachaService {
  static const _rarityWeights = {'UR': 3, 'SR': 12, 'R': 35, 'N': 50};

  static Future<Map<String, dynamic>> _drawOne(
    List<Map<String, dynamic>> allCards,
  ) async {
    final byRarity = <String, List<Map<String, dynamic>>>{};
    for (final card in allCards) {
      final rarity = (card['rarity'] as String?) ?? 'N';
      byRarity.putIfAbsent(rarity, () => []).add(card);
    }

    final roll = Random().nextInt(100);
    String chosenRarity = 'N';
    int cumulative = 0;
    for (final entry in _rarityWeights.entries) {
      cumulative += entry.value;
      if (roll < cumulative) {
        chosenRarity = entry.key;
        break;
      }
    }

    final pool = byRarity[chosenRarity] ?? allCards;
    return pool[Random().nextInt(pool.length)];
  }

  static Future<List<Map<String, dynamic>>> draw(int count) async {
    final snapshot = await FirebaseFirestore.instance.collection('cards').get();
    final allCards = snapshot.docs.map((d) => d.data()).toList();
    if (allCards.isEmpty) throw Exception('カードデータがありません');

    final results = <Map<String, dynamic>>[];
    for (int i = 0; i < count; i++) {
      results.add(await _drawOne(allCards));
    }

    // 11連はSR以上1枚確定
    if (count == 11) {
      final hasHigh = results.any(
        (c) => c['rarity'] == 'UR' || c['rarity'] == 'SR',
      );
      if (!hasHigh) {
        final highSnap = await FirebaseFirestore.instance
            .collection('cards')
            .where('rarity', whereIn: ['UR', 'SR'])
            .get();
        if (highSnap.docs.isNotEmpty) {
          results[count - 1] = highSnap
              .docs[Random().nextInt(highSnap.docs.length)]
              .data();
        }
      }
    }
    return results;
  }

  /// 結果をFirestoreに保存。被りはcountをインクリメント、新規はcount=1で追加。
  /// コインも消費。トランザクションで原子的に処理。
  static Future<void> saveResults(
    String uid,
    List<Map<String, dynamic>> cards,
    int cost,
  ) async {
    final db = FirebaseFirestore.instance;
    final userRef = db.collection('users').doc(uid);
    final ownedRef = userRef.collection('owned_cards');

    await db.runTransaction((tx) async {
      final userDoc = await tx.get(userRef);
      final currentCoins = (userDoc.data()?['coins'] as int?) ?? 0;
      if (currentCoins < cost) throw Exception('銘石が足りません');

      // 既存のowned_cardsを取得（トランザクション外でOK、書き込みのみtx）
      for (final card in cards) {
        final cardId = card['id']?.toString();
        if (cardId == null) continue;

        final existingSnap = await ownedRef
            .where('id', isEqualTo: cardId)
            .limit(1)
            .get();
        if (existingSnap.docs.isNotEmpty) {
          // 被り: countをインクリメント
          tx.update(existingSnap.docs.first.reference, {
            'count': FieldValue.increment(1),
            'lastObtainedAt': FieldValue.serverTimestamp(),
          });
        } else {
          // 新規
          tx.set(ownedRef.doc(), {
            ...card,
            'count': 1,
            'obtainedAt': FieldValue.serverTimestamp(),
            'lastObtainedAt': FieldValue.serverTimestamp(),
          });
        }
      }

      tx.update(userRef, {'coins': FieldValue.increment(-cost)});
    });
  }
}

// ─── Gacha Page ───────────────────────────────────────────────────────────────

class GachaPage extends StatefulWidget {
  const GachaPage({super.key});
  @override
  State<GachaPage> createState() => _GachaPageState();
}

class _GachaPageState extends State<GachaPage> {
  bool _isLoading = false;
  List<Map<String, dynamic>>? _results;

  Future<void> _draw(int count, int cost) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    setState(() {
      _isLoading = true;
      _results = null;
    });

    try {
      final cards = await GachaService.draw(count);
      await GachaService.saveResults(user.uid, cards, cost);
      setState(() => _results = cards);
    } on Exception catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('$e')));
      }
    } finally {
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          // 排出率
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 16),
            decoration: BoxDecoration(
              color: Colors.indigo.shade50,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.indigo.shade200),
            ),
            child: const Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _RarityRate(rarity: 'UR', rate: '3%', color: Colors.amber),
                _RarityRate(rarity: 'SR', rate: '12%', color: Colors.purple),
                _RarityRate(rarity: 'R', rate: '35%', color: Colors.blue),
                _RarityRate(rarity: 'N', rate: '50%', color: Colors.grey),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // ガチャボタン
          Row(
            children: [
              Expanded(
                child: ElevatedButton(
                  onPressed: _isLoading ? null : () => _draw(1, kGachaCost1),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.indigo,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  child: Column(
                    children: [
                      const Text(
                        '1回ガチャ',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.monetization_on,
                            color: Colors.amber,
                            size: 14,
                          ),
                          Text(
                            ' $kGachaCost1 銘石',
                            style: const TextStyle(fontSize: 12),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton(
                  onPressed: _isLoading ? null : () => _draw(11, kGachaCost11),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.deepPurple,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  child: Column(
                    children: [
                      const Text(
                        '11連ガチャ',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.monetization_on,
                            color: Colors.amber,
                            size: 14,
                          ),
                          Text(
                            ' $kGachaCost11 銘石 (SR確定)',
                            style: const TextStyle(fontSize: 12),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // 結果エリア
          if (_isLoading)
            const Expanded(
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircularProgressIndicator(),
                    SizedBox(height: 12),
                    Text('ガチャ中...'),
                  ],
                ),
              ),
            )
          else if (_results != null)
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '結果（${_results!.length}枚）',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: GridView.builder(
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 2,
                            crossAxisSpacing: 8,
                            mainAxisSpacing: 8,
                            childAspectRatio: 2.4,
                          ),
                      itemCount: _results!.length,
                      itemBuilder: (context, i) =>
                          GachaResultCard(data: _results![i]),
                    ),
                  ),
                ],
              ),
            )
          else
            Expanded(
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.auto_awesome,
                      size: 72,
                      color: Colors.indigo.shade200,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'じゃんけんで銘石を稼いでガチャを引こう！',
                      style: TextStyle(color: Colors.grey.shade600),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _RarityRate extends StatelessWidget {
  final String rarity;
  final String rate;
  final Color color;
  const _RarityRate({
    required this.rarity,
    required this.rate,
    required this.color,
  });
  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          rarity,
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: color,
            fontSize: 16,
          ),
        ),
        Text(rate, style: const TextStyle(fontSize: 12, color: Colors.grey)),
      ],
    );
  }
}

class GachaResultCard extends StatelessWidget {
  final Map<String, dynamic> data;
  const GachaResultCard({super.key, required this.data});

  Color get rarityColor {
    switch (data['rarity']) {
      case 'UR':
        return Colors.amber;
      case 'SR':
        return Colors.purple;
      case 'R':
        return Colors.blue;
      default:
        return Colors.grey;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: rarityColor, width: 2),
        color: rarityColor.withOpacity(0.08),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: rarityColor,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Center(
              child: Text(
                data['rarity'] ?? 'N',
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 11,
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  data['text'] ?? '',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
                Text(
                  data['tag'] ?? '',
                  style: const TextStyle(fontSize: 11, color: Colors.grey),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ─── My Cards Page ────────────────────────────────────────────────────────────

class MyCardsPage extends StatelessWidget {
  const MyCardsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return const SizedBox();

    return Scaffold(
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .collection('owned_cards')
            .orderBy('obtainedAt', descending: true)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          final docs = snapshot.data?.docs ?? [];
          if (docs.isEmpty) {
            return const Center(
              child: Text(
                'まだカードがありません。\nガチャを引いてみよう！',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey),
              ),
            );
          }
          return ListView.builder(
            itemCount: docs.length,
            itemBuilder: (context, i) {
              final data = docs[i].data() as Map<String, dynamic>;
              return KotowazaCard(data: data, docRef: docs[i].reference);
            },
          );
        },
      ),
    );
  }
}

// ─── Kotowaza Card（被り交換ボタン付き） ────────────────────────────────────

class KotowazaCard extends StatelessWidget {
  final Map<String, dynamic> data;
  final DocumentReference docRef;
  const KotowazaCard({super.key, required this.data, required this.docRef});

  Color get rarityColor {
    switch (data['rarity']) {
      case 'UR':
        return Colors.amber;
      case 'SR':
        return Colors.purple;
      case 'R':
        return Colors.blue;
      default:
        return Colors.grey;
    }
  }

  Color get tagColor {
    switch (data['tag']) {
      case '攻':
        return Colors.red.shade100;
      case '守':
        return Colors.green.shade100;
      case '奇':
        return Colors.orange.shade100;
      default:
        return Colors.grey.shade100;
    }
  }

  int get duplicateCount => ((data['count'] as int?) ?? 1) - 1; // 被り枚数（1枚目を除く）

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: ListTile(
        leading: Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: rarityColor,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Center(
                child: Text(
                  data['rarity'] ?? '',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
            // 所持枚数バッジ
            if ((data['count'] as int? ?? 1) > 1)
              Positioned(
                right: -6,
                top: -6,
                child: Container(
                  padding: const EdgeInsets.all(3),
                  decoration: const BoxDecoration(
                    color: Colors.red,
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    '×${data['count']}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 9,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
          ],
        ),
        title: Text(
          data['text'] ?? '',
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: Text(data['meaning'] ?? ''),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: tagColor,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(data['tag'] ?? ''),
            ),
            // 被り交換ボタン
            if (duplicateCount > 0) ...[
              const SizedBox(width: 4),
              IconButton(
                icon: const Icon(Icons.currency_exchange, color: Colors.amber),
                tooltip: '被り$duplicateCount枚 → $duplicateCount銘石に交換',
                onPressed: () => _exchangeDuplicates(context),
              ),
            ],
          ],
        ),
        onTap: () => _showDetail(context),
      ),
    );
  }

  /// 被り枚数をすべて銘石に交換
  Future<void> _exchangeDuplicates(BuildContext context) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    final dup = duplicateCount;
    if (dup <= 0) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('被り交換'),
        content: Text('「${data['text']}」の被り $dup 枚を\n$dup 銘石に交換しますか？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('キャンセル'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.amber,
              foregroundColor: Colors.white,
            ),
            child: const Text('交換する'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      final db = FirebaseFirestore.instance;
      await db.runTransaction((tx) async {
        final snap = await tx.get(docRef);
        final currentCount =
            (snap.data() as Map<String, dynamic>?)?['count'] as int? ?? 1;
        final toExchange = currentCount - 1;
        if (toExchange <= 0) return;

        tx.update(docRef, {'count': 1}); // 1枚だけ残す
        tx.update(db.collection('users').doc(user.uid), {
          'coins': FieldValue.increment(toExchange),
        });
      });
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('$dup 銘石を獲得しました！')));
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('エラー: $e')));
      }
    }
  }

  void _showDetail(BuildContext context) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(data['text'] ?? ''),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '読み：${data['reading'] ?? ''}',
              style: const TextStyle(color: Colors.grey),
            ),
            const SizedBox(height: 8),
            Text('意味：${data['meaning'] ?? ''}'),
            const SizedBox(height: 8),
            Text('由来：${data['origin'] ?? ''}'),
            const SizedBox(height: 8),
            Text(
              '所持：${data['count'] ?? 1}枚（被り：$duplicateCount枚）',
              style: const TextStyle(color: Colors.grey, fontSize: 13),
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: () async {
                Navigator.pop(context);
                await _setMotto(context, data);
              },
              icon: const Icon(Icons.star),
              label: const Text('座右の銘に設定する'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.indigo,
                foregroundColor: Colors.white,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('閉じる'),
          ),
        ],
      ),
    );
  }

  Future<void> _setMotto(
    BuildContext context,
    Map<String, dynamic> cardData,
  ) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    final db = FirebaseFirestore.instance;
    final mottoId = cardData['id'];
    if (mottoId == null) return;

    try {
      await db.runTransaction((tx) async {
        final mottoRef = db.collection('mottos').doc(mottoId);
        final mottoDoc = await tx.get(mottoRef);
        if (mottoDoc.exists && mottoDoc.data()?['uid'] != null) {
          throw Exception('すでに他のユーザーが座右の銘に設定しています');
        }
        final userRef = db.collection('users').doc(user.uid);
        final userDoc = await tx.get(userRef);
        final currentMotto = userDoc.data()?['motto'];
        if (currentMotto != null) {
          tx.delete(db.collection('mottos').doc(currentMotto));
        }
        tx.set(mottoRef, {
          'uid': user.uid,
          'cardId': mottoId,
          'text': cardData['text'],
          'setAt': FieldValue.serverTimestamp(),
        });
        tx.update(userRef, {'motto': mottoId});
      });
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('「${cardData['text']}」を座右の銘に設定しました！')),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('エラー：$e')));
      }
    }
  }
}

// ─── Profile Page ─────────────────────────────────────────────────────────────

class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return const SizedBox();

    return Scaffold(
      body: StreamBuilder<DocumentSnapshot>(
        stream: FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData)
            return const Center(child: CircularProgressIndicator());
          final userData = snapshot.data!.data() as Map<String, dynamic>?;
          final mottoId = userData?['motto'];
          final coins = userData?['coins'] ?? 0;

          return SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                CircleAvatar(
                  radius: 48,
                  backgroundImage: user.photoURL != null
                      ? NetworkImage(user.photoURL!)
                      : null,
                  child: user.photoURL == null
                      ? const Icon(Icons.person, size: 48)
                      : null,
                ),
                const SizedBox(height: 16),
                Text(
                  user.displayName ?? '名無し',
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),

                // 銘石残高
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.monetization_on, color: Colors.amber),
                    const SizedBox(width: 4),
                    Text(
                      '$coins 銘石',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),

                // 所持カード枚数
                StreamBuilder<QuerySnapshot>(
                  stream: FirebaseFirestore.instance
                      .collection('users')
                      .doc(user.uid)
                      .collection('owned_cards')
                      .snapshots(),
                  builder: (context, cardSnap) {
                    final docs = cardSnap.data?.docs ?? [];
                    final kinds = docs.length;
                    final total = docs.fold<int>(0, (sum, d) {
                      final data = d.data() as Map<String, dynamic>;
                      return sum + ((data['count'] as int?) ?? 1);
                    });
                    return Text(
                      '所持: $total枚 / $kinds種類',
                      style: const TextStyle(color: Colors.grey),
                    );
                  },
                ),
                const SizedBox(height: 24),

                // 座右の銘
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.indigo.shade50,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Colors.indigo.shade200),
                  ),
                  child: Column(
                    children: [
                      const Text(
                        '座右の銘',
                        style: TextStyle(color: Colors.grey, fontSize: 12),
                      ),
                      const SizedBox(height: 8),
                      if (mottoId == null)
                        const Text(
                          '未設定',
                          style: TextStyle(fontSize: 20, color: Colors.grey),
                        )
                      else
                        FutureBuilder<DocumentSnapshot>(
                          future: FirebaseFirestore.instance
                              .collection('cards')
                              .doc(mottoId)
                              .get(),
                          builder: (context, cs) {
                            if (!cs.hasData)
                              return const CircularProgressIndicator();
                            final cardData =
                                cs.data!.data() as Map<String, dynamic>?;
                            return Text(
                              cardData?['text'] ?? '',
                              style: const TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.bold,
                                color: Colors.indigo,
                              ),
                            );
                          },
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                ElevatedButton.icon(
                  onPressed: () => FirebaseAuth.instance.signOut(),
                  icon: const Icon(Icons.logout),
                  label: const Text('ログアウト'),
                  style: ElevatedButton.styleFrom(foregroundColor: Colors.red),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
