import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../shared/widgets/banner_ad_widget.dart';
import '../providers/account_provider.dart';
import '../models/member_model.dart';

class MembersScreen extends ConsumerWidget {
  final String accountId;
  const MembersScreen({super.key, required this.accountId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final membersAsync = ref.watch(accountMembersProvider(accountId));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Account Members'),
        actions: [
          IconButton(
            icon: const Icon(Icons.person_add),
            onPressed: () => _showInviteDialog(context, ref),
          ),
        ],
      ),
      body: membersAsync.when(
        data: (members) => ListView.builder(
          itemCount: members.length,
          itemBuilder: (context, index) {
            final member = members[index];
            return ListTile(
              title: Text(member.email ?? 'No Email'),
              subtitle: Text('Role: ${member.role}'),
              trailing: PopupMenuButton<String>(
                onSelected: (val) {
                  if (val == 'remove') {
                    ref.read(accountRepositoryProvider).removeMember(accountId, member.userId);
                  } else {
                    ref.read(accountRepositoryProvider).updateMemberRole(accountId, member.userId, val);
                  }
                },
                itemBuilder: (context) => [
                  const PopupMenuItem(value: 'admin', child: Text('Set as Admin')),
                  const PopupMenuItem(value: 'manager', child: Text('Set as Manager')),
                  const PopupMenuItem(value: 'remove', child: Text('Remove', style: TextStyle(color: Colors.red))),
                ],
              ),
            );
          },
        ),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text(e.toString())),
      ),
      bottomNavigationBar: BannerAdWidget(),
    );
  }

  void _showInviteDialog(BuildContext context, WidgetRef ref) {
    final emailController = TextEditingController();
    String role = 'manager';

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: const Text('Invite Member'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: emailController, decoration: const InputDecoration(labelText: 'Email')),
              DropdownButton<String>(
                value: role,
                items: ['admin', 'manager'].map((r) => DropdownMenuItem(value: r, child: Text(r))).toList(),
                onChanged: (v) => setState(() => role = v!),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () async {
                try {
                  await ref.read(accountRepositoryProvider).addMemberByEmail(accountId, emailController.text, role);
                  if (context.mounted) Navigator.pop(context);
                } catch (e) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
                  }
                }
              },
              child: const Text('Invite'),
            ),
          ],
        ),
      ),
    );
  }
}
