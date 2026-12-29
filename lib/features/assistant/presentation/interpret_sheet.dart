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

/// Burnt-orange tint colours from the design (light / derived dark),
/// matching tasks_screen.dart / task_card.dart.
const _accentLight = Color(0xFF9E5013);
const _accentDark = Color(0xFFD98A4A);
const _tintLight = Color(0xFFFBEEDD);
const _tintDark = Color(0xFF3A2F24);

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
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final accent = dark ? _accentDark : _accentLight;
    final tint = dark ? _tintDark : _tintLight;
    final errorStyle = TextStyle(color: scheme.error);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'AI suggestions',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: scheme.onSurface,
            ),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: scheme.surfaceContainerLow,
              border: Border.all(color: scheme.outline),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(
              widget.note.content,
              maxLines: 4,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(height: 16),
          FutureBuilder<Proposal>(
            future: _proposal,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: _ThinkingDots()),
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
                      style: OutlinedButton.styleFrom(
                        foregroundColor: scheme.onSurface,
                        padding: const EdgeInsets.symmetric(vertical: 11),
                        shape: StadiumBorder(
                          side: BorderSide(color: scheme.onSurface, width: 1.5),
                        ),
                      ),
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
                  if (proposal.message.isNotEmpty) ...[
                    Text(proposal.message),
                    const SizedBox(height: 12),
                  ],
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: tint,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.auto_awesome, size: 16, color: accent),
                            const SizedBox(width: 6),
                            Text(
                              'Proposed changes',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: scheme.onSurface,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        if (empty)
                          const Text('No tasks suggested.')
                        else
                          OperationList(proposal.operations),
                        if (_error != null) ...[
                          const SizedBox(height: 8),
                          Text(_error!, style: errorStyle),
                        ],
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton(
                                onPressed: () => Navigator.pop(context),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: scheme.onSurface,
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 11,
                                  ),
                                  shape: StadiumBorder(
                                    side: BorderSide(
                                      color: scheme.onSurface,
                                      width: 1.5,
                                    ),
                                  ),
                                ),
                                child: const Text('Reject'),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: FilledButton(
                                onPressed: empty || _applying
                                    ? null
                                    : () => _apply(proposal),
                                style: FilledButton.styleFrom(
                                  backgroundColor: scheme.primary,
                                  foregroundColor: scheme.onPrimary,
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 11,
                                  ),
                                  shape: const StadiumBorder(),
                                ),
                                child: const Text('Create tasks'),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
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

/// Native pulsing thinking dots in a tint pill, shown while loading.
///
/// Local copy of the assistant sheet's dots (see assistant_sheet.dart);
/// respects reduced motion by staying static. The controller is disposed
/// with the widget.
class _ThinkingDots extends StatefulWidget {
  const _ThinkingDots();

  @override
  State<_ThinkingDots> createState() => _ThinkingDotsState();
}

class _ThinkingDotsState extends State<_ThinkingDots>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  var _started = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (!MediaQuery.of(context).disableAnimations) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Widget _dot(int index, Color accent) {
    final phase = (_controller.value + index / 3) % 1;
    final wave = phase < 0.5 ? phase * 2 : 2 - phase * 2;
    return Opacity(
      opacity: 0.35 + 0.65 * wave,
      child: Transform.scale(
        scale: 0.75 + 0.5 * wave,
        child: Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(color: accent, shape: BoxShape.circle),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final accent = dark ? _accentDark : _accentLight;
    final tint = dark ? _tintDark : _tintLight;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: tint,
        borderRadius: BorderRadius.circular(999),
      ),
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final dots = <Widget>[];
          for (var i = 0; i < 3; i++) {
            if (i > 0) dots.add(const SizedBox(width: 4));
            dots.add(_dot(i, accent));
          }
          return Row(mainAxisSize: MainAxisSize.min, children: dots);
        },
      ),
    );
  }
}
