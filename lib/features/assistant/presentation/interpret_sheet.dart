import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/widgets/common.dart';
import '../../inbox/application/inbox_providers.dart';
import '../../inbox/data/inbox_table.dart';
import '../application/apply_proposal.dart';
import '../data/assistant_api.dart';
import '../domain/proposal.dart';
import 'operation_list.dart';

/// Turns one inbox note into suggested tasks.
Future<void> openInterpretSheet(BuildContext context, InboxItem note) =>
    showFormSheet(context, _InterpretSheet(note));

class _InterpretSheet extends ConsumerStatefulWidget {
  const _InterpretSheet(this.note);

  final InboxItem note;

  @override
  ConsumerState<_InterpretSheet> createState() => _InterpretSheetState();
}

class _InterpretSheetState extends ConsumerState<_InterpretSheet> {
  late Future<Proposal> _proposal;
  String? _error;
  bool _applying = false;

  @override
  void initState() {
    super.initState();
    _request();
  }

  void _request() {
    _proposal = ref.read(assistantApiProvider).interpret(widget.note.content);
  }

  Future<void> _apply(Proposal proposal) async {
    setState(() => _applying = true);
    final applier = ref.read(proposalApplierProvider);
    final inbox = ref.read(inboxRepositoryProvider);
    final navigator = Navigator.of(context);
    try {
      await applier.apply(proposal.operations);
      await inbox.setStatus(widget.note.id, InboxStatus.processed);
      if (mounted) navigator.pop();
    } catch (e) {
      if (mounted) {
        setState(() {
          _applying = false;
          _error = '$e';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final errorStyle = TextStyle(color: Theme.of(context).colorScheme.error);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('AI suggestions', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          Text(
            widget.note.content,
            maxLines: 4,
            overflow: TextOverflow.ellipsis,
          ),
          const Divider(height: 24),
          FutureBuilder<Proposal>(
            future: _proposal,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: CircularProgressIndicator()),
                );
              }
              if (snapshot.hasError) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('${snapshot.error}', style: errorStyle),
                    const SizedBox(height: 12),
                    OutlinedButton(
                      onPressed: () => setState(_request),
                      child: const Text('Try again'),
                    ),
                  ],
                );
              }
              final proposal = snapshot.requireData;
              final empty = proposal.operations.isEmpty;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (proposal.message.isNotEmpty) Text(proposal.message),
                  const SizedBox(height: 12),
                  if (empty) const Text('No tasks suggested.'),
                  OperationList(proposal.operations),
                  if (_error != null) Text(_error!, style: errorStyle),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.pop(context),
                          child: const Text('Reject'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: FilledButton(
                          onPressed: empty || _applying
                              ? null
                              : () => _apply(proposal),
                          child: const Text('Create tasks'),
                        ),
                      ),
                    ],
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
