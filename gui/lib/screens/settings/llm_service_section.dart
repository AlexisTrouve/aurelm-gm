import 'package:flutter/material.dart';

import '../../widgets/llm_service_form.dart';

/// Settings card for the service that answers the chat.
class LlmServiceSection extends StatelessWidget {
  const LlmServiceSection({super.key});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Service LLM du chat (compatible OpenAI)',
                style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 4),
            Text(
              'Les questions, et les passages de la base utiles pour y répondre, '
              'sont envoyés à ce service.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            LlmServiceForm(
              submitLabel: 'Enregistrer',
              onSaved: () => ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                  content: Text('Enregistré. Redémarre Aurelm pour appliquer.'))),
            ),
          ],
        ),
      ),
    );
  }
}
