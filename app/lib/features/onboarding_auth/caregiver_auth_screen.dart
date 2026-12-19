import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/session/session_and_api_engine.dart';
import '../../design_system/aman_theme.dart';
import '../../design_system/senior_action_card_button.dart';
import '../../design_system/senior_scaffold.dart';

class CaregiverAuthScreen extends ConsumerStatefulWidget {
  const CaregiverAuthScreen({super.key});

  @override
  ConsumerState<CaregiverAuthScreen> createState() => _CaregiverAuthScreenState();
}

class _CaregiverAuthScreenState extends ConsumerState<CaregiverAuthScreen> {
  final TextEditingController _emailController = TextEditingController(text: 'youssef.demo@amansenior.ma');
  final TextEditingController _passwordController = TextEditingController(text: 'DemoPass123!');
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final SessionAndApiEngine engine = ref.read(sessionAndApiEngineProvider);
      final AuthSessionState session = await engine.login(
        identifier: _emailController.text.trim(),
        secret: _passwordController.text,
      );
      ref.read(authSessionStateProvider.notifier).state = session;
      if (mounted) Navigator.of(context).popUntil((Route<dynamic> r) => r.isFirst);
    } catch (_) {
      setState(() => _error = 'Identifiants invalides ou serveur inaccessible');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SeniorScaffold(
      title: 'Espace Proche Aidant',
      subtitle: 'Suivi filtré selon le consentement du senior',
      showHomeButton: true,
      body: SingleChildScrollView(
        padding: const EdgeInsetsDirectional.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            TextField(
              controller: _emailController,
              keyboardType: TextInputType.emailAddress,
              decoration: InputDecoration(
                labelText: 'E-mail',
                prefixIcon: const Icon(Icons.email_outlined),
                filled: true,
                fillColor: Theme.of(context).colorScheme.surface,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(20)),
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _passwordController,
              obscureText: true,
              decoration: InputDecoration(
                labelText: 'Mot de passe',
                prefixIcon: const Icon(Icons.lock_outline),
                filled: true,
                fillColor: Theme.of(context).colorScheme.surface,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(20)),
              ),
            ),
            if (_error != null) ...<Widget>[
              const SizedBox(height: 10),
              Text(
                _error!,
                style: TextStyle(color: AmanPalette.light.urgentSosRed, fontSize: 16, fontWeight: FontWeight.w700),
              ),
            ],
            const SizedBox(height: 18),
            SeniorActionCardButton(
              icon: Icons.login_rounded,
              label: 'Connexion Proche / Admin',
              isLoading: _loading,
              onPressed: _submit,
            ),
            const SizedBox(height: 16),
            const Text('Comptes démo synthétiques (RG-8) :', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                ActionChip(
                  label: const Text('Youssef (Complet)'),
                  onPressed: () => setState(() {
                    _emailController.text = 'youssef.demo@amansenior.ma';
                    _passwordController.text = 'DemoPass123!';
                  }),
                ),
                ActionChip(
                  label: const Text('Khadija (Médic. masqués)'),
                  onPressed: () => setState(() {
                    _emailController.text = 'khadija.demo@amansenior.ma';
                    _passwordController.text = 'DemoPass123!';
                  }),
                ),
                ActionChip(
                  label: const Text('Admin technique'),
                  onPressed: () => setState(() {
                    _emailController.text = 'admin.demo@amansenior.ma';
                    _passwordController.text = 'AdminPass123!';
                  }),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
