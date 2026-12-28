import 'package:flutter/material.dart';

import '../../widgets/llm_service_form.dart';

/// Wizard step 1 for a build without an enrollment server: name the chat service, or
/// go on without one. Everything but the chat works then, so it must not block setup.
class LlmServiceStep extends StatelessWidget {
  final VoidCallback onDone;
  const LlmServiceStep({super.key, required this.onDone});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          "L'agent de chat a besoin d'un service LLM compatible OpenAI. Tes questions et "
          "les passages de ta base utiles pour y répondre lui sont envoyés.",
        ),
        const SizedBox(height: 16),
        LlmServiceForm(submitLabel: 'Continuer', onSaved: onDone),
        const SizedBox(height: 8),
        TextButton(
          key: const Key('llm_skip'),
          onPressed: onDone,
          child: const Text('Continuer sans agent de chat'),
        ),
        Text(
          'Modifiable plus tard dans les réglages.',
          style: Theme.of(context).textTheme.bodySmall,
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}
