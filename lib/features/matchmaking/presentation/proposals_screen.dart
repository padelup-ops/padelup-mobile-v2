import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../services/matchmaking_service.dart';

class ProposalsScreen extends StatefulWidget {
  const ProposalsScreen({super.key});
  @override
  State<ProposalsScreen> createState() => _ProposalsScreenState();
}

class _ProposalsScreenState extends State<ProposalsScreen> with SingleTickerProviderStateMixin {
  late TabController _tabs;
  List<dynamic> _sent = [];
  List<dynamic> _received = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 2, vsync: this);
    _load();
  }

  @override
  void dispose() { _tabs.dispose(); super.dispose(); }

  Future<void> _load() async {
    final res = await MatchmakingService.instance.getProposals();
    if (res['success']) {
      setState(() {
        _sent = res['data']['sent'] ?? [];
        _received = res['data']['received'] ?? [];
        _loading = false;
      });
    } else {
      setState(() => _loading = false);
    }
  }

  Future<void> _respond(int id, String action) async {
    final res = await MatchmakingService.instance.respondToProposal(id, action);
    if (res['success']) {
      _load();
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(action == 'accept' ? '✅ Proposition acceptée !' : 'Proposition refusée'),
        backgroundColor: action == 'accept' ? Colors.green : Colors.grey,
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.transparent, elevation: 0,
        title: Text('Propositions', style: AppTextStyles.h5),
        bottom: TabBar(
          controller: _tabs,
          labelColor: AppColors.primary,
          unselectedLabelColor: AppColors.textSecondary,
          indicatorColor: AppColors.primary,
          tabs: [
            Tab(text: 'Reçues (${_received.length})'),
            Tab(text: 'Envoyées (${_sent.length})'),
          ],
        ),
      ),
      body: _loading ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
        : TabBarView(controller: _tabs, children: [
          _buildList(_received, isReceived: true),
          _buildList(_sent, isReceived: false),
        ]),
    );
  }

  Widget _buildList(List items, {required bool isReceived}) {
    if (items.isEmpty) return Center(child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const Icon(Icons.mail_outline, size: 48, color: AppColors.textSecondary),
        const SizedBox(height: 12),
        Text(isReceived ? 'Aucune proposition reçue' : 'Aucune proposition envoyée',
          style: AppTextStyles.bodyMedium.copyWith(color: AppColors.textSecondary)),
      ],
    ));
    return RefreshIndicator(
      onRefresh: _load, color: AppColors.primary,
      child: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: items.length,
        separatorBuilder: (_, __) => const SizedBox(height: 10),
        itemBuilder: (_, i) => _ProposalCard(
          proposal: items[i],
          isReceived: isReceived,
          onRespond: _respond,
        ),
      ),
    );
  }
}

class _ProposalCard extends StatelessWidget {
  final Map<String, dynamic> proposal;
  final bool isReceived;
  final Function(int, String) onRespond;
  const _ProposalCard({required this.proposal, required this.isReceived, required this.onRespond});

  static const _statusColors = {
    'pending': Colors.orange,
    'accepted': Colors.green,
    'declined': Colors.red,
    'cancelled': Colors.grey,
    'expired': Colors.grey,
  };

  @override
  Widget build(BuildContext context) {
    final name = isReceived ? proposal['sender_username'] : proposal['receiver_username'];
    final avatar = isReceived ? proposal['sender_avatar'] : proposal['receiver_avatar'];
    final status = proposal['status'] as String? ?? 'pending';
    final statusColor = _statusColors[status] ?? Colors.grey;
    final isPending = status == 'pending';

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 8)],
      ),
      padding: const EdgeInsets.all(14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          CircleAvatar(
            radius: 22,
            backgroundImage: avatar != null ? NetworkImage(avatar) : null,
            backgroundColor: AppColors.primary.withOpacity(0.1),
            child: avatar == null ? Text((name ?? '?')[0].toUpperCase(),
              style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.bold)) : null,
          ),
          const SizedBox(width: 10),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(name ?? '', style: AppTextStyles.bodyMedium.copyWith(fontWeight: FontWeight.w600)),
            Text('${proposal['time_slot_display']} • ${proposal['proposed_date']}',
              style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary)),
          ])),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: statusColor.withOpacity(0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(proposal['status_display'] ?? status,
              style: TextStyle(color: statusColor, fontSize: 11, fontWeight: FontWeight.w600)),
          ),
        ]),
        if ((proposal['location_text'] as String? ?? '').isNotEmpty) ...[
          const SizedBox(height: 8),
          Row(children: [
            const Icon(Icons.location_on, size: 13, color: AppColors.textSecondary),
            const SizedBox(width: 4),
            Text(proposal['location_text'], style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary)),
          ]),
        ],
        if ((proposal['message'] as String? ?? '').isNotEmpty) ...[
          const SizedBox(height: 6),
          Text('"${proposal['message']}"',
            style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary, fontStyle: FontStyle.italic)),
        ],
        if (isReceived && isPending) ...[
          const SizedBox(height: 12),
          Row(children: [
            Expanded(child: OutlinedButton(
              onPressed: () => onRespond(proposal['id'], 'decline'),
              style: OutlinedButton.styleFrom(foregroundColor: Colors.red),
              child: const Text('Refuser'),
            )),
            const SizedBox(width: 10),
            Expanded(child: ElevatedButton(
              onPressed: () => onRespond(proposal['id'], 'accept'),
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
              child: const Text('Accepter', style: TextStyle(color: Colors.white)),
            )),
          ]),
        ],
      ]),
    );
  }
}
