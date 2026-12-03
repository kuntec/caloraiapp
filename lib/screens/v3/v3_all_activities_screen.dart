import 'package:calorai/api/api_call.dart';
import 'package:calorai/models/RecentActivityData.dart';
import 'package:calorai/screens/v3/core/v3_theme.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

class V3AllActivitiesScreen extends StatefulWidget {
  final String date; // yyyy-MM-dd

  const V3AllActivitiesScreen({super.key, required this.date});

  @override
  State<V3AllActivitiesScreen> createState() => _V3AllActivitiesScreenState();
}

class _V3AllActivitiesScreenState extends State<V3AllActivitiesScreen>
    with SingleTickerProviderStateMixin {
  final _api = ApiCall();
  List<Activities> _all = [];
  bool _loading = true;
  late TabController _tab;

  @override
  void initState() {
    super.initState();
    _tab = TabController(length: 3, vsync: this);
    _tab.addListener(() => setState(() {}));
    _load();
  }

  @override
  void dispose() {
    _tab.dispose();
    super.dispose();
  }

  Future<String> _token() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('token') ?? '';
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final token = await _token();
      final data = await _api.recentActivity(widget.date, token);
      _all = data.activities ?? [];
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  List<Activities> get _filtered {
    switch (_tab.index) {
      case 1:
        return _all.where((a) => a.type == 'food').toList();
      case 2:
        return _all.where((a) => a.type == 'exercise').toList();
      default:
        return _all;
    }
  }

  Future<void> _delete(Activities item) async {
    final id = item.id?.toString() ?? '';
    if (id.isEmpty) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Delete Entry',
            style: TextStyle(fontWeight: FontWeight.w700)),
        content: Text(
          'Remove "${item.title}" from your log?',
          style: const TextStyle(fontSize: 15),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel',
                style: TextStyle(color: Color(0xFF62708E))),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete',
                style: TextStyle(color: Colors.red, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      final token = await _token();
      if (item.type == 'food') {
        await _api.deleteFoodLog(id, token);
      } else {
        await _api.deleteExerciseLog(id, token);
      }
      setState(() => _all.removeWhere((a) => a.id == item.id));
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Failed to delete. Try again.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final dateLabel = _formatDate(widget.date);
    return Scaffold(
      backgroundColor: v3Bg,
      appBar: AppBar(
        backgroundColor: v3Bg,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded,
              size: 20, color: v3Ink),
          onPressed: () => Navigator.pop(context),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('All Logged',
                style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: v3Ink)),
            Text(dateLabel,
                style: const TextStyle(fontSize: 13, color: v3Muted)),
          ],
        ),
        bottom: TabBar(
          controller: _tab,
          indicatorColor: v3Green,
          indicatorWeight: 2.5,
          labelColor: v3Green,
          unselectedLabelColor: v3Muted,
          labelStyle: const TextStyle(
              fontSize: 14, fontWeight: FontWeight.w700),
          unselectedLabelStyle: const TextStyle(
              fontSize: 14, fontWeight: FontWeight.w500),
          tabs: const [
            Tab(text: 'All'),
            Tab(text: 'Food'),
            Tab(text: 'Exercise'),
          ],
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: v3Green))
          : RefreshIndicator(
              color: v3Green,
              onRefresh: _load,
              child: _filtered.isEmpty
                  ? _emptyState()
                  : ListView.separated(
                      padding:
                          const EdgeInsets.fromLTRB(16, 12, 16, 32),
                      itemCount: _filtered.length,
                      separatorBuilder: (_, __) =>
                          const SizedBox(height: 10),
                      itemBuilder: (_, i) =>
                          _ActivityCard(
                            item: _filtered[i],
                            onDelete: () => _delete(_filtered[i]),
                          ),
                    ),
            ),
    );
  }

  Widget _emptyState() {
    final labels = ['items', 'food', 'exercise'];
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            _tab.index == 2
                ? Icons.directions_run_rounded
                : Icons.restaurant_menu_rounded,
            size: 60,
            color: v3Muted.withValues(alpha: 0.3),
          ),
          const SizedBox(height: 12),
          Text('No ${labels[_tab.index]} logged',
              style: const TextStyle(color: v3Muted, fontSize: 15)),
        ],
      ),
    );
  }

  String _formatDate(String yyyyMmDd) {
    try {
      final d = DateTime.parse(yyyyMmDd);
      final today = DateTime.now();
      if (d.year == today.year &&
          d.month == today.month &&
          d.day == today.day) return 'Today';
      return DateFormat('EEEE, MMM d').format(d);
    } catch (_) {
      return yyyyMmDd;
    }
  }
}

// ── Single activity card ───────────────────────────────────────────────────

class _ActivityCard extends StatelessWidget {
  final Activities item;
  final VoidCallback onDelete;

  const _ActivityCard({required this.item, required this.onDelete});

  @override
  Widget build(BuildContext context) {
    final isFood = item.type == 'food';

    return Dismissible(
      key: ValueKey(item.id),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        decoration: BoxDecoration(
          color: const Color(0xFFFFEBEB),
          borderRadius: BorderRadius.circular(16),
        ),
        child: const Icon(Icons.delete_rounded,
            color: Colors.red, size: 26),
      ),
      confirmDismiss: (_) async {
        onDelete();
        return false; // actual removal handled in onDelete
      },
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: const [
            BoxShadow(
              color: Color(0x0D000000),
              blurRadius: 8,
              offset: Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          children: [
            // ── Left icon / image ──────────────────────────────────
            ClipRRect(
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(16),
                bottomLeft: Radius.circular(16),
              ),
              child: SizedBox(
                width: 72,
                height: 72,
                child: (isFood && (item.imageUrl ?? '').isNotEmpty)
                    ? Image.network(
                        item.imageUrl!,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) =>
                            _iconBox(isFood),
                      )
                    : _iconBox(isFood),
              ),
            ),

            // ── Details ────────────────────────────────────────────
            Expanded(
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.title ?? '',
                      style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: v3Ink),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      item.subtitle ?? item.time ?? '',
                      style: const TextStyle(
                          fontSize: 12, color: v3Muted),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (!isFood && item.durationMin != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        '${item.durationMin} min  •  ${item.intensity ?? ''}',
                        style: const TextStyle(
                            fontSize: 12, color: v3Muted),
                      ),
                    ],
                  ],
                ),
              ),
            ),

            // ── Calories + delete ──────────────────────────────────
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '${item.calories ?? 0}',
                    style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: v3Orange),
                  ),
                  const Text('kcal',
                      style: TextStyle(fontSize: 11, color: v3Muted)),
                  const SizedBox(height: 6),
                  GestureDetector(
                    onTap: onDelete,
                    child: Container(
                      padding: const EdgeInsets.all(5),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFF0F0),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(Icons.delete_outline_rounded,
                          color: Colors.red, size: 18),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _iconBox(bool isFood) => Container(
        width: 72,
        height: 72,
        color: isFood
            ? const Color(0xFFE6F4EE)
            : const Color(0xFFE8F5E9),
        child: Icon(
          isFood
              ? Icons.restaurant_menu_rounded
              : Icons.directions_run_rounded,
          color: v3Green,
          size: 28,
        ),
      );
}
