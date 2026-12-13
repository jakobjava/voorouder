/// What agents proposed, to accept or reject: each proposal with the
/// changes it would make, the evidence for it, and why.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:voorouder_core/voorouder_core.dart';

import '../look/theme.dart';
import '../session.dart';
import '../widgets.dart';
import '../words.dart';
import 'proposal_text.dart';

class ProposalsPage extends StatelessWidget {
  const ProposalsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final session = SessionScope.of(context);
    final tree = session.tree;
    final t = Tones.of(context);
    final all = tree.all<Proposal>().toList()
      ..sort((a, b) => b.created.at.compareTo(a.created.at));
    final pending = all
        .where((p) => p.status == ProposalStatus.pending)
        .toList();
    final decided = all
        .where((p) => p.status != ProposalStatus.pending)
        .toList();
    final selected =
        tree.get<Proposal>(session.selectedProposalId) ?? pending.firstOrNull;

    Widget tile(Proposal p) => ListTile(
      selected: p.id == selected?.id,
      title: Text(p.summary, maxLines: 2, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        '${authorLabel(p.created.by)} · ${_day(p.created.at)}'
        '${p.status == ProposalStatus.pending ? '' : ' · ${_status(p.status)}'}',
        style: TextStyle(color: t.muted, fontSize: 12.5),
      ),
      trailing: p.status == ProposalStatus.pending
          ? null
          : Icon(
              p.status == ProposalStatus.accepted ? Icons.check : Icons.close,
              size: 16,
              color: t.faint,
            ),
      onTap: () => session.showProposal(p.id),
    );

    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        SizedBox(
          width: 340,
          child: Material(
            color: t.panel,
            child: all.isEmpty
                ? const Padding(
                    padding: EdgeInsets.all(18),
                    child: Quiet(
                      'Nog geen voorstellen. Agents die via voorouder-mcp '
                      'onderzoek doen, stellen hier voor wat ze vonden; '
                      'niets verandert voor je het overneemt.',
                    ),
                  )
                : ListView(
                    padding: const EdgeInsets.all(6),
                    children: <Widget>[
                      _ListHeader('Wacht op jou (${pending.length})'),
                      if (pending.isEmpty)
                        const Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 6,
                          ),
                          child: Quiet('Niets.'),
                        ),
                      for (final p in pending) tile(p),
                      if (decided.isNotEmpty) ...<Widget>[
                        const _ListHeader('Eerder'),
                        for (final p in decided) tile(p),
                      ],
                    ],
                  ),
          ),
        ),
        const VerticalDivider(width: 1),
        Expanded(
          child: selected == null
              ? const Center(child: Quiet('Kies een voorstel.'))
              : _ProposalView(
                  key: ValueKey<String>(selected.id),
                  proposal: selected,
                ),
        ),
      ],
    );
  }

  static String _day(DateTime at) {
    final l = at.toLocal();
    return '${l.day} ${dutchMonths[l.month - 1]} ${l.year}';
  }

  static String _status(ProposalStatus s) => switch (s) {
    ProposalStatus.pending => 'wacht',
    ProposalStatus.accepted => 'overgenomen',
    ProposalStatus.rejected => 'afgewezen',
  };
}

class _ListHeader extends StatelessWidget {
  const _ListHeader(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(14, 14, 14, 4),
    child: Text(
      text.toUpperCase(),
      style: TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.8,
        color: Tones.of(context).muted,
      ),
    ),
  );
}

class _ProposalView extends StatelessWidget {
  const _ProposalView({super.key, required this.proposal});

  final Proposal proposal;

  @override
  Widget build(BuildContext context) {
    final session = SessionScope.of(context);
    final tree = session.tree;
    final t = Tones.of(context);
    final p = proposal;
    final pending = p.status == ProposalStatus.pending;
    final resolved = pending ? session.resolve(p) : const <ResolvedChange>[];
    final stale = resolved.where((r) => r.stale).toList();
    final conflicts = <String>{for (final r in resolved) ...r.conflicts};
    final changes = describeProposal(tree, p);
    final evidence = proposalEvidence(tree, p);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(36, 28, 36, 48),
      child: Align(
        alignment: Alignment.topLeft,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 820),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(
                    child: SelectableText(
                      p.summary,
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  if (pending) ...<Widget>[
                    const SizedBox(width: 12),
                    OutlinedButton.icon(
                      onPressed: () => _reject(context, session),
                      icon: const Icon(Icons.close, size: 16),
                      label: const Text('Afwijzen'),
                    ),
                    const SizedBox(width: 8),
                    FilledButton.icon(
                      onPressed: () => _accept(context, session),
                      icon: const Icon(Icons.check, size: 16),
                      label: const Text('Overnemen'),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'Voorgesteld door ${authorLabel(p.created.by)} op '
                '${ProposalsPage._day(p.created.at)}'
                '${p.decided == null ? '' : ' · ${ProposalsPage._status(p.status)} op ${ProposalsPage._day(p.decided!.at)}'}',
                style: TextStyle(color: t.muted),
              ),
              if (stale.isNotEmpty)
                Container(
                  margin: const EdgeInsets.only(top: 14),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: t.selection,
                    borderRadius: AppTheme.radius,
                  ),
                  child: Text(
                    'Een deel hiervan is intussen gewijzigd. Overnemen voegt '
                    'de voorgestelde wijzigingen toe aan wat er nu staat'
                    '${conflicts.isEmpty ? '.' : '; waar beide hetzelfde veranderden (${conflicts.join(', ')}), blijft het zoals het nu is.'}',
                  ),
                ),
              if (p.reasoning != null) ...<Widget>[
                const SectionTitle('Waarom'),
                SelectableText(
                  p.reasoning!,
                  style: const TextStyle(height: 1.5),
                ),
              ],
              const SectionTitle('Wijzigingen'),
              for (final c in changes)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Icon(
                            c.isNew
                                ? Icons.add_circle_outline
                                : Icons.edit_outlined,
                            size: 16,
                            color: t.accent,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              c.title,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                      for (final l in c.lines)
                        Padding(
                          padding: const EdgeInsets.only(left: 24, top: 3),
                          child: Text(l, style: TextStyle(color: t.muted)),
                        ),
                    ],
                  ),
                ),
              if (evidence.isNotEmpty) ...<Widget>[
                const SectionTitle('Bewijs'),
                for (final c in evidence) _Evidence(citation: c, tree: tree),
              ],
              if (p.notes.isNotEmpty) ...<Widget>[
                const SectionTitle('Notities'),
                for (final n in p.notes) Text(n),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Future<String?> _note(BuildContext context, String title, String yes) async {
    final controller = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: SizedBox(
          width: 460,
          child: Field(
            label: 'Notitie voor de agent (mag leeg)',
            controller: controller,
            lines: 3,
            autofocus: true,
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Annuleren'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(controller.text),
            child: Text(yes),
          ),
        ],
      ),
    );
    controller.dispose();
    return result;
  }

  Future<void> _accept(BuildContext context, TreeSession session) async {
    if (await session.accept(proposal)) {
      session.message.value = 'Overgenomen: ${proposal.summary}.';
    }
  }

  Future<void> _reject(BuildContext context, TreeSession session) async {
    final note = await _note(context, 'Voorstel afwijzen', 'Afwijzen');
    if (note == null) return;
    await session.reject(proposal, note: note);
  }
}

class _Evidence extends StatelessWidget {
  const _Evidence({required this.citation, required this.tree});

  final Citation citation;
  final FamilyTree tree;

  @override
  Widget build(BuildContext context) {
    final t = Tones.of(context);
    final c = citation;
    final source = tree.get<Source>(c.sourceId);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text.rich(
            TextSpan(
              children: <InlineSpan>[
                TextSpan(
                  text: source?.title ?? 'Onbekende bron',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                if (c.page != null)
                  TextSpan(
                    text: ' · ${c.page}',
                    style: TextStyle(color: t.muted),
                  ),
                if (c.date != null)
                  TextSpan(
                    text: ' · ${c.date!.dutch}',
                    style: TextStyle(color: t.muted),
                  ),
                if (c.confidence != Confidence.unknown)
                  TextSpan(
                    text: ' · ${confidenceLabel(c.confidence)}',
                    style: TextStyle(color: t.muted),
                  ),
              ],
            ),
          ),
          if (c.url != null)
            LinkText(
              c.url!,
              onTap: () => unawaited(launchUrl(Uri.parse(c.url!))),
            ),
          if (c.transcription != null)
            Container(
              margin: const EdgeInsets.only(top: 6),
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
              decoration: BoxDecoration(
                border: Border(left: BorderSide(color: t.line, width: 3)),
              ),
              child: SelectableText(
                c.transcription!,
                style: const TextStyle(
                  fontStyle: FontStyle.italic,
                  height: 1.45,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
