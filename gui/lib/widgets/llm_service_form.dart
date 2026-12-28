import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/enrollment_provider.dart';

/// Asks which OpenAI-compatible service answers the chat: address, model, key.
///
/// Shared by the first-run wizard and Settings, so there is one place that validates
/// and stores it. The key is optional: a service running on this machine needs none.
class LlmServiceForm extends ConsumerStatefulWidget {
  final String submitLabel;
  final VoidCallback onSaved;
  const LlmServiceForm({super.key, required this.submitLabel, required this.onSaved});

  @override
  ConsumerState<LlmServiceForm> createState() => _LlmServiceFormState();
}

class _LlmServiceFormState extends ConsumerState<LlmServiceForm> {
  final _url = TextEditingController();
  final _model = TextEditingController();
  final _key = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final service = await ref.read(keyStoreProvider).readLlmService();
      if (!mounted) return;
      _url.text = service.baseUrl;
      _model.text = service.model;
      _key.text = service.apiKey;
    } catch (_) {
      // Secure storage unavailable: start from empty fields, saving will say so.
    }
  }

  @override
  void dispose() {
    _url.dispose();
    _model.dispose();
    _key.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final url = Uri.tryParse(_url.text.trim());
    if (url == null || !url.isScheme('http') && !url.isScheme('https') || url.host.isEmpty) {
      return setState(() => _error = 'Adresse invalide : elle commence par http:// ou https://.');
    }
    if (_model.text.trim().isEmpty) {
      return setState(() => _error = 'Indique le nom du modèle, tel que le service le connaît.');
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref.read(keyStoreProvider).writeLlmService((
        baseUrl: url.toString(),
        model: _model.text.trim(),
        apiKey: _key.text.trim(),
      ));
      ref.invalidate(llmServiceProvider); // the next bot start must use the new values
      if (mounted) widget.onSaved();
    } catch (e) {
      if (mounted) setState(() => _error = "Enregistrement impossible : $e");
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          key: const Key('llm_url_field'),
          controller: _url,
          decoration: const InputDecoration(
            labelText: 'Adresse du service',
            hintText: 'https://api.openai.com/v1',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          key: const Key('llm_model_field'),
          controller: _model,
          decoration: const InputDecoration(
            labelText: 'Modèle',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          key: const Key('llm_key_field'),
          controller: _key,
          obscureText: true,
          decoration: InputDecoration(
            labelText: "Clé d'API (vide si le service n'en demande pas)",
            border: const OutlineInputBorder(),
            errorText: _error,
            errorMaxLines: 3,
          ),
        ),
        const SizedBox(height: 16),
        FilledButton(
          key: const Key('llm_submit'),
          onPressed: _saving ? null : _submit,
          child: Text(widget.submitLabel),
        ),
      ],
    );
  }
}
