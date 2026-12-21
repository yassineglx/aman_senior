import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../../core/session/session_and_api_engine.dart';
import '../../design_system/aman_theme.dart';
import '../../design_system/senior_action_card_button.dart';
import '../../design_system/senior_scaffold.dart';
import 'pairing_repository.dart';
import 'senior_caregiver_permissions_screen.dart';

class PairingHubScreen extends ConsumerStatefulWidget {
  const PairingHubScreen({super.key});

  @override
  ConsumerState<PairingHubScreen> createState() => _PairingHubScreenState();
}

class _PairingHubScreenState extends ConsumerState<PairingHubScreen> {
  final TextEditingController _codeController = TextEditingController();
  InvitationModel? _createdInvite;
  List<CareLinkModel> _links = const <CareLinkModel>[];
  bool _loading = false;
  String? _message;

  @override
  void initState() {
    super.initState();
    _refreshLinks();
  }

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  Future<void> _refreshLinks() async {
    setState(() => _loading = true);
    try {
      final AuthSessionState session = ref.read(authSessionStateProvider);
      final List<CareLinkModel> list = await ref.read(pairingRepositoryProvider).listLinks(session);
      if (mounted) setState(() => _links = list);
    } catch (_) {
      if (mounted) setState(() => _message = 'Impossible de charger vos proches.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _generateCode() async {
    final AuthSessionState session = ref.read(authSessionStateProvider);
    final InvitationModel inv = await ref.read(pairingRepositoryProvider).createInvitation(session);
    setState(() {
      _createdInvite = inv;
      _message = 'Code valable 24h (usage unique).';
    });
  }

  Future<void> _acceptCode() async {
    final String code = _codeController.text.trim();
    if (code.length < 8) {
      setState(() => _message = 'Saisissez le code à 8 caractères.');
      return;
    }
    try {
      final AuthSessionState session = ref.read(authSessionStateProvider);
      await ref.read(pairingRepositoryProvider).acceptInvitation(session, code);
      _codeController.clear();
      setState(() => _message = 'Lien créé — en attente de confirmation.');
      await _refreshLinks();
    } catch (_) {
      setState(() => _message = 'Code invalide, expiré ou déjà utilisé.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final AuthSessionState session = ref.watch(authSessionStateProvider);
    final bool isSenior = session.role == AppUserRole.senior;

    return SeniorScaffold(
      title: isSenior ? 'Mes proches & Permissions' : 'Associer un senior',
      subtitle: 'Rassurer vos proches, sans surveillance.',
      showHomeButton: true,
      body: ListView(
        padding: const EdgeInsetsDirectional.all(16),
        children: <Widget>[
          SeniorActionCardButton(
            icon: Icons.qr_code_2_rounded,
            label: "Générer un code d'invitation (24h)",
            onPressed: _generateCode,
          ),
          if (_createdInvite != null) ...<Widget>[
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsetsDirectional.all(18),
                child: Column(
                  children: <Widget>[
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: QrImageView(
                        key: const Key('pairing_qr_code'),
                        data: _createdInvite!.qrPayload,
                        size: 200,
                        backgroundColor: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      _createdInvite!.code,
                      style: TextStyle(
                        fontSize: 30,
                        letterSpacing: 3,
                        fontWeight: FontWeight.w800,
                        color: AmanPalette.light.brandPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(minimumSize: const Size(160, 48)),
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: _createdInvite!.code));
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('Code ${_createdInvite!.code} copié ✓')),
                        );
                      },
                      icon: const Icon(Icons.copy_rounded, size: 18),
                      label: const Text('Copier le code'),
                    ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 14),
          Card(
            child: Padding(
              padding: const EdgeInsetsDirectional.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  const Text('Entrer un code reçu (8 caractères)', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _codeController,
                    textCapitalization: TextCapitalization.characters,
                    decoration: InputDecoration(
                      hintText: 'ABCD-EFGH',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(18)),
                    ),
                  ),
                  const SizedBox(height: 10),
                  SeniorActionCardButton(
                    icon: Icons.link_rounded,
                    label: 'Associer',
                    outlined: true,
                    onPressed: _acceptCode,
                  ),
                ],
              ),
            ),
          ),
          if (_message != null) ...<Widget>[
            const SizedBox(height: 10),
            Text(_message!, style: TextStyle(color: AmanPalette.light.brandPrimary, fontSize: 16, fontWeight: FontWeight.w700)),
          ],
          const SizedBox(height: 18),
          Text(
            isSenior ? 'Proches liés (${_links.length}/5)' : 'Seniors liés (${_links.length})',
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 10),
          if (_loading)
            const Center(child: Padding(padding: EdgeInsets.all(20), child: CircularProgressIndicator()))
          else if (_links.isEmpty)
            const Card(child: Padding(padding: EdgeInsets.all(18), child: Text('Aucun lien actif pour le moment.')))
          else
            ..._links.map(
              (CareLinkModel l) => Card(
                child: ListTile(
                  minVerticalPadding: 14,
                  leading: const CircleAvatar(child: Icon(Icons.person_rounded)),
                  title: Text(
                    isSenior ? l.caregiverName : l.seniorName,
                    style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text('${l.status} • Rang ${l.permissions.escalationRank}'),
                  trailing: const Icon(Icons.chevron_right_rounded, size: 28),
                  onTap: !isSenior
                      ? null
                      : () async {
                          final bool? changed = await Navigator.of(context).push<bool>(
                            MaterialPageRoute<bool>(
                              builder: (_) => SeniorCaregiverPermissionsScreen(link: l),
                            ),
                          );
                          if (changed == true) await _refreshLinks();
                        },
                ),
              ),
            ),
        ],
      ),
    );
  }
}
