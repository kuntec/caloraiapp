import 'package:calorai/screens/v3/widgets/free_tries_badge.dart';
import 'package:calorai/services/free_generations.dart';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:http/http.dart' as http;
import 'package:calorai/api/api_resources.dart';

// ── Color tokens ──────────────────────────────────────────────────────────────
const _bg    = Color(0xFF0F172A);
const _card  = Color(0xFF1E293B);
const _ink   = Color(0xFFE2E8F0);
const _muted = Color(0xFF64748B);
const _green = Color(0xFF059669);
const _white = Color(0xFFFFFFFF);

// ── Data models ───────────────────────────────────────────────────────────────
class _Challenge {
  final String id, key, title, description, icon, type, unit, difficulty, color;
  final int target, durationDays;
  final bool joined;
  final _Participation? participation;

  _Challenge({
    required this.id, required this.key, required this.title,
    required this.description, required this.icon, required this.type,
    required this.unit, required this.difficulty, required this.color,
    required this.target, required this.durationDays,
    required this.joined, this.participation,
  });

  factory _Challenge.fromJson(Map j) => _Challenge(
    id:          j['_id'] ?? '',
    key:         j['key'] ?? '',
    title:       j['title'] ?? '',
    description: j['description'] ?? '',
    icon:        j['icon'] ?? '🏆',
    type:        j['type'] ?? '',
    unit:        j['unit'] ?? '',
    difficulty:  j['difficulty'] ?? 'Medium',
    color:       j['color'] ?? '#059669',
    target:      (j['target'] ?? 0).toInt(),
    durationDays:(j['durationDays'] ?? 7).toInt(),
    joined:      j['joined'] ?? false,
    participation: j['participation'] != null
        ? _Participation.fromJson(j['participation']) : null,
  );

  Color get accentColor {
    try {
      final hex = color.replaceAll('#', '');
      return Color(int.parse('FF$hex', radix: 16));
    } catch (_) { return _green; }
  }
}

class _Participation {
  final String id, groupCode, startDate, endDate;
  final int progress;
  final bool completed;

  _Participation({
    required this.id, required this.groupCode, required this.startDate,
    required this.endDate, required this.progress, required this.completed,
  });

  factory _Participation.fromJson(Map j) => _Participation(
    id:        j['_id'] ?? '',
    groupCode: j['groupCode'] ?? '',
    startDate: j['startDate'] ?? '',
    endDate:   j['endDate'] ?? '',
    progress:  (j['progress'] ?? 0).toInt(),
    completed: j['completed'] ?? false,
  );
}

class _LeaderboardEntry {
  final int rank;
  final String name;
  final int progress;
  final bool completed;

  _LeaderboardEntry({required this.rank, required this.name,
      required this.progress, required this.completed});

  factory _LeaderboardEntry.fromJson(Map j) => _LeaderboardEntry(
    rank:      (j['rank'] ?? 0).toInt(),
    name:      j['name'] ?? 'Anonymous',
    progress:  (j['progress'] ?? 0).toInt(),
    completed: j['completed'] ?? false,
  );
}

// ── Main screen ───────────────────────────────────────────────────────────────
class V3ChallengesScreen extends StatefulWidget {
  const V3ChallengesScreen({super.key});

  @override
  State<V3ChallengesScreen> createState() => _V3ChallengesScreenState();
}

class _V3ChallengesScreenState extends State<V3ChallengesScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tab;
  List<_Challenge> _all = [];
  List<_Participation> _myParts = [];
  List<_Challenge> _myChallenges = [];
  bool _loading = true;
  String? _token;

  @override
  void initState() {
    super.initState();
    _tab = TabController(length: 2, vsync: this);
    _init();
  }

  Future<void> _init() async {
    final prefs = await SharedPreferences.getInstance();
    _token = prefs.getString('token');
    await Future.wait([_loadAll(), _loadMy()]);
    if (mounted) setState(() => _loading = false);
  }

  Map<String, String> get _headers => {
    'Content-Type': 'application/json',
    'Authorization': 'Bearer $_token',
  };

  Future<void> _loadAll() async {
    try {
      final r = await http.get(
        Uri.parse(APIResource.CHALLENGES_LIST),
        headers: _headers,
      );
      if (r.statusCode == 200) {
        final data = jsonDecode(r.body);
        final list = (data['challenges'] as List)
            .map((j) => _Challenge.fromJson(j)).toList();
        if (mounted) setState(() => _all = list);
      }
    } catch (_) {}
  }

  Future<void> _loadMy() async {
    try {
      final r = await http.get(
        Uri.parse(APIResource.CHALLENGES_MY),
        headers: _headers,
      );
      if (r.statusCode == 200) {
        final data = jsonDecode(r.body);
        final parts = (data['participations'] as List);
        final challenges = parts.map((p) {
          final c = _Challenge.fromJson(p['challengeId'] ?? {});
          final part = _Participation.fromJson(p);
          return _Challenge(
            id: c.id, key: c.key, title: c.title, description: c.description,
            icon: c.icon, type: c.type, unit: c.unit, difficulty: c.difficulty,
            color: c.color, target: c.target, durationDays: c.durationDays,
            joined: true, participation: part,
          );
        }).toList();
        if (mounted) setState(() => _myChallenges = challenges);
      }
    } catch (_) {}
  }

  Future<void> _startChallenge(_Challenge c) async {
    // 3 free tries (starting or joining), then the paywall (the server keeps the count).
    if (!await FreeGenerations.checkAndGate(context, FreeGenerations.challenge)) return;
    if (!mounted) return;
    final r = await http.post(
      Uri.parse('${APIResource.CHALLENGES_START}/${c.id}/start'),
      headers: _headers,
    );
    if (FreeGenerations.isLimitResponse(r)) {
      if (mounted) await FreeGenerations.showPaywall(context);
      return;
    }
    if (r.statusCode == 200) {
      FreeGenerations.markUsed(FreeGenerations.challenge);
      final data = jsonDecode(r.body);
      final groupCode = data['groupCode'] as String;
      await _loadAll();
      await _loadMy();
      if (mounted) {
        _showInviteSheet(c, groupCode);
      }
    } else {
      _showSnack('Failed to start challenge');
    }
  }

  Future<void> _joinByCode() async {
    if (!await FreeGenerations.checkAndGate(context, FreeGenerations.challenge)) return;
    if (!mounted) return;
    final ctrl = TextEditingController();
    final code = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _card,
        title: const Text('Enter Invite Code', style: TextStyle(color: _ink)),
        content: TextField(
          controller: ctrl,
          style: const TextStyle(color: _ink, letterSpacing: 4, fontSize: 20),
          textCapitalization: TextCapitalization.characters,
          decoration: InputDecoration(
            hintText: 'ABC123',
            hintStyle: TextStyle(color: _muted),
            enabledBorder: OutlineInputBorder(
              borderSide: BorderSide(color: _muted),
              borderRadius: BorderRadius.circular(10),
            ),
            focusedBorder: OutlineInputBorder(
              borderSide: BorderSide(color: _green),
              borderRadius: BorderRadius.circular(10),
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text('Cancel', style: TextStyle(color: _muted))),
          TextButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim().toUpperCase()),
            child: Text('Join', style: TextStyle(color: _green, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );

    if (code == null || code.isEmpty) return;

    final r = await http.post(
      Uri.parse(APIResource.CHALLENGES_JOIN_CODE),
      headers: _headers,
      body: jsonEncode({'code': code}),
    );
    if (FreeGenerations.isLimitResponse(r)) {
      if (mounted) await FreeGenerations.showPaywall(context);
      return;
    }
    if (r.statusCode == 200) {
      FreeGenerations.markUsed(FreeGenerations.challenge);
      _showSnack('Joined challenge!');
      await Future.wait([_loadAll(), _loadMy()]);
      _tab.animateTo(1);
    } else {
      final data = jsonDecode(r.body);
      _showSnack(data['message'] ?? 'Invalid code');
    }
  }

  Future<void> _showLeaderboard(_Challenge c) async {
    final groupCode = c.participation?.groupCode;
    if (groupCode == null) return;

    List<_LeaderboardEntry> board = [];
    final r = await http.get(
      Uri.parse('${APIResource.CHALLENGES_LEADERBOARD}/$groupCode'),
      headers: _headers,
    );
    if (r.statusCode == 200) {
      final data = jsonDecode(r.body);
      board = (data['leaderboard'] as List)
          .map((j) => _LeaderboardEntry.fromJson(j)).toList();
    }

    if (!mounted) return;
    showModalBottomSheet(
      context: context,
      backgroundColor: _card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => _LeaderboardSheet(
        challenge: c,
        board: board,
        onShare: () { Navigator.pop(ctx); _showInviteSheet(c, groupCode); },
      ),
    );
  }

  void _showInviteSheet(_Challenge c, String groupCode) {
    showModalBottomSheet(
      context: context,
      backgroundColor: _card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => _InviteSheet(challenge: c, groupCode: groupCode),
    );
  }

  void _showSnack(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: _card),
    );
  }

  @override
  void dispose() { _tab.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        backgroundColor: _bg,
        foregroundColor: _ink,
        elevation: 0,
        title: const Text('Challenges', style: TextStyle(fontWeight: FontWeight.bold)),
        actions: [
          const Center(child: FreeTriesBadge(feature: FreeGenerations.challenge)),
          TextButton.icon(
            onPressed: _joinByCode,
            icon: const Icon(Icons.qr_code_rounded, color: _green, size: 18),
            label: const Text('Join', style: TextStyle(color: _green, fontWeight: FontWeight.w600)),
          ),
        ],
        bottom: TabBar(
          controller: _tab,
          indicatorColor: _green,
          labelColor: _green,
          unselectedLabelColor: _muted,
          tabs: const [
            Tab(text: 'Browse'),
            Tab(text: 'My Challenges'),
          ],
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: _green))
          : TabBarView(
              controller: _tab,
              children: [
                _BrowseTab(challenges: _all, onStart: _startChallenge),
                _MyChallengesTab(challenges: _myChallenges, onLeaderboard: _showLeaderboard),
              ],
            ),
    );
  }
}

// ── Browse tab ────────────────────────────────────────────────────────────────
class _BrowseTab extends StatelessWidget {
  final List<_Challenge> challenges;
  final Future<void> Function(_Challenge) onStart;

  const _BrowseTab({required this.challenges, required this.onStart});

  @override
  Widget build(BuildContext context) {
    if (challenges.isEmpty) {
      return const Center(child: Text('No challenges available', style: TextStyle(color: _muted)));
    }
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: challenges.length,
      itemBuilder: (_, i) => _ChallengeCard(c: challenges[i], onStart: onStart),
    );
  }
}

class _ChallengeCard extends StatefulWidget {
  final _Challenge c;
  final Future<void> Function(_Challenge) onStart;
  const _ChallengeCard({required this.c, required this.onStart});

  @override
  State<_ChallengeCard> createState() => _ChallengeCardState();
}

class _ChallengeCardState extends State<_ChallengeCard> {
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    final accent = c.accentColor;
    final diffColor = c.difficulty == 'Easy'
        ? const Color(0xFF059669)
        : c.difficulty == 'Hard'
            ? const Color(0xFFDC2626)
            : const Color(0xFFF59E0B);

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: _card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: c.joined ? accent.withOpacity(0.5) : Colors.transparent),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Text(c.icon, style: const TextStyle(fontSize: 28)),
              const SizedBox(width: 10),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(c.title, style: const TextStyle(color: _ink, fontWeight: FontWeight.bold, fontSize: 15)),
                const SizedBox(height: 2),
                Row(children: [
                  _Chip(c.difficulty, diffColor),
                  const SizedBox(width: 6),
                  _Chip('${c.durationDays} days', _muted),
                ]),
              ])),
              if (c.joined)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: accent.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text('Joined', style: TextStyle(color: accent, fontSize: 11, fontWeight: FontWeight.w600)),
                ),
            ]),
            const SizedBox(height: 10),
            Text(c.description, style: const TextStyle(color: _muted, fontSize: 13, height: 1.4)),
            const SizedBox(height: 14),
            Row(children: [
              Icon(Icons.flag_rounded, color: accent, size: 16),
              const SizedBox(width: 4),
              Text('Goal: ${c.target} ${c.unit}', style: TextStyle(color: accent, fontSize: 13, fontWeight: FontWeight.w500)),
            ]),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _busy ? null : () async {
                  setState(() => _busy = true);
                  await widget.onStart(c);
                  setState(() => _busy = false);
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: c.joined ? _card : accent,
                  foregroundColor: c.joined ? accent : _white,
                  side: c.joined ? BorderSide(color: accent) : null,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
                child: _busy
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: _white))
                    : Text(c.joined ? 'Restart & Get New Code' : 'Start Challenge',
                        style: const TextStyle(fontWeight: FontWeight.bold)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── My Challenges tab ─────────────────────────────────────────────────────────
class _MyChallengesTab extends StatelessWidget {
  final List<_Challenge> challenges;
  final void Function(_Challenge) onLeaderboard;

  const _MyChallengesTab({required this.challenges, required this.onLeaderboard});

  @override
  Widget build(BuildContext context) {
    if (challenges.isEmpty) {
      return Center(child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('🏁', style: TextStyle(fontSize: 48)),
          const SizedBox(height: 12),
          const Text('No active challenges', style: TextStyle(color: _ink, fontSize: 16, fontWeight: FontWeight.bold)),
          const SizedBox(height: 6),
          const Text('Browse and start one!', style: TextStyle(color: _muted)),
        ],
      ));
    }
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: challenges.length,
      itemBuilder: (_, i) => _MyCard(c: challenges[i], onLeaderboard: onLeaderboard),
    );
  }
}

class _MyCard extends StatelessWidget {
  final _Challenge c;
  final void Function(_Challenge) onLeaderboard;
  const _MyCard({required this.c, required this.onLeaderboard});

  @override
  Widget build(BuildContext context) {
    final p = c.participation!;
    final accent = c.accentColor;
    final pct = (p.progress / c.target).clamp(0.0, 1.0);

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: _card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: p.completed ? const Color(0xFFFFD700).withOpacity(0.5) : accent.withOpacity(0.3)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Text(c.icon, style: const TextStyle(fontSize: 24)),
            const SizedBox(width: 10),
            Expanded(child: Text(c.title,
                style: const TextStyle(color: _ink, fontWeight: FontWeight.bold, fontSize: 15))),
            if (p.completed)
              const Text('✅', style: TextStyle(fontSize: 20)),
          ]),
          const SizedBox(height: 12),

          // Progress bar
          Row(children: [
            Expanded(child: ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: pct,
                backgroundColor: _bg,
                valueColor: AlwaysStoppedAnimation(p.completed ? const Color(0xFFFFD700) : accent),
                minHeight: 8,
              ),
            )),
            const SizedBox(width: 10),
            Text('${p.progress}/${c.target}',
                style: TextStyle(color: accent, fontWeight: FontWeight.bold, fontSize: 13)),
          ]),
          const SizedBox(height: 8),

          Row(children: [
            Icon(Icons.calendar_today_rounded, color: _muted, size: 13),
            const SizedBox(width: 4),
            Text('${p.startDate} → ${p.endDate}',
                style: const TextStyle(color: _muted, fontSize: 12)),
          ]),
          const SizedBox(height: 14),

          // Group code + leaderboard
          Row(children: [
            Expanded(child: GestureDetector(
              onTap: () {
                Clipboard.setData(ClipboardData(text: p.groupCode));
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Invite code copied!'), backgroundColor: _card),
                );
              },
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: _bg,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: accent.withOpacity(0.3)),
                ),
                child: Row(children: [
                  Icon(Icons.share_rounded, color: accent, size: 15),
                  const SizedBox(width: 8),
                  Text('Code: ', style: TextStyle(color: _muted, fontSize: 13)),
                  Text(p.groupCode,
                      style: TextStyle(color: accent, fontWeight: FontWeight.bold,
                          fontSize: 15, letterSpacing: 3)),
                ]),
              ),
            )),
            const SizedBox(width: 10),
            GestureDetector(
              onTap: () => onLeaderboard(c),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: accent.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(children: [
                  Icon(Icons.leaderboard_rounded, color: accent, size: 15),
                  const SizedBox(width: 6),
                  Text('Board', style: TextStyle(color: accent, fontWeight: FontWeight.w600, fontSize: 13)),
                ]),
              ),
            ),
          ]),
        ]),
      ),
    );
  }
}

// ── Invite bottom sheet ───────────────────────────────────────────────────────
class _InviteSheet extends StatelessWidget {
  final _Challenge challenge;
  final String groupCode;
  const _InviteSheet({required this.challenge, required this.groupCode});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 40, height: 4,
            decoration: BoxDecoration(color: _muted, borderRadius: BorderRadius.circular(2))),
        const SizedBox(height: 20),
        Text(challenge.icon, style: const TextStyle(fontSize: 40)),
        const SizedBox(height: 12),
        Text('Challenge Started! 🎉',
            style: const TextStyle(color: _ink, fontWeight: FontWeight.bold, fontSize: 20)),
        const SizedBox(height: 6),
        Text('Share this code with friends to compete together',
            style: const TextStyle(color: _muted, fontSize: 13),
            textAlign: TextAlign.center),
        const SizedBox(height: 24),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
          decoration: BoxDecoration(
            color: _bg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: _green.withOpacity(0.4)),
          ),
          child: Text(groupCode,
              style: const TextStyle(color: _green, fontSize: 32,
                  fontWeight: FontWeight.bold, letterSpacing: 8)),
        ),
        const SizedBox(height: 20),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: groupCode));
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Code copied to clipboard!'), backgroundColor: _card),
              );
            },
            icon: const Icon(Icons.copy_rounded, size: 18),
            label: const Text('Copy Code', style: TextStyle(fontWeight: FontWeight.bold)),
            style: ElevatedButton.styleFrom(
              backgroundColor: _green,
              foregroundColor: _white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
          ),
        ),
        const SizedBox(height: 10),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Done', style: TextStyle(color: _muted)),
        ),
      ]),
    );
  }
}

// ── Leaderboard bottom sheet ──────────────────────────────────────────────────
class _LeaderboardSheet extends StatelessWidget {
  final _Challenge challenge;
  final List<_LeaderboardEntry> board;
  final VoidCallback onShare;
  const _LeaderboardSheet({required this.challenge, required this.board, required this.onShare});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 40, height: 4,
            decoration: BoxDecoration(color: _muted, borderRadius: BorderRadius.circular(2))),
        const SizedBox(height: 16),
        Row(children: [
          Text(challenge.icon, style: const TextStyle(fontSize: 24)),
          const SizedBox(width: 10),
          Expanded(child: Text(challenge.title,
              style: const TextStyle(color: _ink, fontWeight: FontWeight.bold, fontSize: 16))),
          TextButton.icon(
            onPressed: onShare,
            icon: const Icon(Icons.share_rounded, size: 15, color: _green),
            label: const Text('Invite', style: TextStyle(color: _green, fontSize: 13)),
          ),
        ]),
        const Divider(color: Color(0xFF334155), height: 24),
        if (board.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 20),
            child: Text('No participants yet', style: TextStyle(color: _muted)),
          )
        else
          ...board.take(10).map((e) => _LeaderboardRow(e: e, target: challenge.target, unit: challenge.unit)),
        const SizedBox(height: 10),
      ]),
    );
  }
}

class _LeaderboardRow extends StatelessWidget {
  final _LeaderboardEntry e;
  final int target;
  final String unit;
  const _LeaderboardRow({required this.e, required this.target, required this.unit});

  @override
  Widget build(BuildContext context) {
    final medal = e.rank == 1 ? '🥇' : e.rank == 2 ? '🥈' : e.rank == 3 ? '🥉' : '  ${e.rank}';
    final pct = (e.progress / target).clamp(0.0, 1.0);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(children: [
        SizedBox(width: 32, child: Text(medal,
            style: TextStyle(fontSize: e.rank <= 3 ? 20 : 14, color: _muted))),
        const SizedBox(width: 8),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(e.name, style: const TextStyle(color: _ink, fontWeight: FontWeight.w500, fontSize: 14)),
          const SizedBox(height: 4),
          ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: LinearProgressIndicator(
              value: pct,
              backgroundColor: _bg,
              valueColor: AlwaysStoppedAnimation(
                  e.completed ? const Color(0xFFFFD700) : _green),
              minHeight: 5,
            ),
          ),
        ])),
        const SizedBox(width: 10),
        Text('${e.progress}/$target',
            style: const TextStyle(color: _muted, fontSize: 12)),
        if (e.completed) const Text(' ✅', style: TextStyle(fontSize: 12)),
      ]),
    );
  }
}

// ── Helper widgets ────────────────────────────────────────────────────────────
class _Chip extends StatelessWidget {
  final String label;
  final Color color;
  const _Chip(this.label, this.color);

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
    decoration: BoxDecoration(
      color: color.withOpacity(0.15),
      borderRadius: BorderRadius.circular(6),
    ),
    child: Text(label, style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w500)),
  );
}
