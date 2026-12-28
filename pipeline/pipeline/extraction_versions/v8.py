"""v8-negshot: v7 base (v4+temp0) + negative few-shot examples.

Key insight: small LLMs learn more from "DON'T do this" examples than rules.
Targets the 6 FP patterns: generics, Chef de X, paraphrases, descriptions,
hallucinations from other turns, inventions.
"""

from .base import ExtractionVersion
from .v4 import _V4_FACTS_PROMPT, _V4_ENTITY_PROMPT

_V8_SYSTEM_QWEN = """Tu es un extracteur d'entites pour un jeu de civilisation. Texte narratif -> JSON.

REGLE ABSOLUE : Extrais UNIQUEMENT des noms qui apparaissent TEXTUELLEMENT dans le passage. JAMAIS de paraphrase, synonyme, ou invention.

METHODE : Lis le texte, puis passe en revue CHAQUE categorie ci-dessous. Pour chaque categorie, relis le texte et cherche TOUTES les mentions.

CATEGORIES A VERIFIER (dans cet ordre) :
1. CASTES : noms avec tirets (Sans-vals, Songes-bien, Vals-clairs), "Enfants de/du/des..." (Enfants du Rivage, Enfants des Brumes), "Caste de..."
2. PERSONNES/GROUPES : noms avec tirets (Plumes-Rousses), titres de groupes (Loups Guetteurs, Annonceurs, Pisteurs, Porteurs de Lampe)
3. INSTITUTIONS : "Conclave des...", "Hall des...", "Tribunal des...", "Assemblee des...", "Maison des...", "Jonction des...", "Conseil..."
4. LIEUX : noms propres (Ravin Salin, Jonction, Enceinte), "Zone + adjectif" (Zone claire, Zone obscure), "Niches des...", tout lieu avec majuscule
5. TECHNOLOGIES : objets nommes (Pierre Chantante, Sistres, Entailles du Ravin, Nodoglyphes, Lances, Gourdins, Pieux, Pontons, Blocs calibres, Miel de Roche)
6. CROYANCES/LOIS : "Loi de/du...", "Culte des...", "Rituel du...", "Yeux de..."
7. EVENEMENTS : "Grande Traversée", "Nuit des Lampions", "Fièvre des..."
8. CIVILISATIONS : Masques de Sel, Velkarites, Jonctiens, Morvala, etc.
9. CREATURES : Crins-Libres, Grumelins

ERREURS A NE PAS FAIRE (exemples concrets) :
- PAS de mots generiques seuls : "Foyer" NON, "Maison" NON, "Entree" NON, "Montagnes" NON, "Vallee" NON, "Briques" NON, "Resines" NON, "Fibres" NON. Par contre "Maison des Releves" OUI, "Atelier du Savoir" OUI.
- PAS de "Chef de/du X" : "Chef du Conclave des Arpenteurs" NON -> extrais "Conclave des Arpenteurs". "Chef du Tribunal" NON -> extrais "Tribunal des Voeux".
- PAS de paraphrases : "Pierre qui chante" NON -> le vrai nom est "Pierre Chantante". "Sistres geants" NON -> le vrai nom est "Sistres". "Chèvres qui écoutent" NON.
- PAS de descriptions generiques : "Outils emousses" NON, "Jonc et cuir" NON, "Colline verte" NON, "Sagesse des hauteurs" NON.
- PAS d'entites inventees : si le nom n'apparait pas EXACTEMENT dans le texte, ne l'extrais pas.

/no_think
Reponds UNIQUEMENT en JSON valide. Pas de texte avant ou apres le JSON.

Exemple :
Texte : "Le chef du Conclave des Arpenteurs ordonne aux Sans-vals de fabriquer de la pierre chantante dans la maison. Les Loups Guetteurs partent vers l'Enceinte avec des outils emousses et des briques."

BON :
{
  "technologies": ["pierre chantante"],
  "resources": [],
  "beliefs": [],
  "geography": ["Enceinte"],
  "entities": [
    {"name": "Conclave des Arpenteurs", "type": "institution", "context": "ordonne la fabrication"},
    {"name": "Sans-vals", "type": "caste", "context": "fabriquent pierre chantante"},
    {"name": "Pierre Chantante", "type": "technology", "context": "fabrication ordonnee"},
    {"name": "Loups Guetteurs", "type": "person", "context": "partent vers l'Enceinte"},
    {"name": "Enceinte", "type": "place", "context": "destination des Loups"}
  ]
}
MAUVAIS (ne fais JAMAIS ca) : "Chef du Conclave des Arpenteurs", "maison", "outils emousses", "briques", "pierre qui chante"."""

_V8_SYSTEM_LLAMA = """Tu es un extracteur d'entites pour un jeu de civilisation. Texte narratif -> JSON.

Extrais UNIQUEMENT des noms EXACTS du texte. Pas de paraphrase, pas d'invention.
Verifie chaque categorie : castes, personnes, institutions, lieux, technologies, croyances, evenements, civilisations, creatures.
NE FAIS PAS : mots seuls generiques (maison, foyer, briques), "Chef du X" (extrais X), paraphrases (pierre qui chante -> Pierre Chantante).
Reponds UNIQUEMENT en JSON valide."""

# Reuse v4 prompts directly (same user prompts as v7/v4)
_V8_FACTS_PROMPT = _V4_FACTS_PROMPT
_V8_ENTITY_PROMPT = _V4_ENTITY_PROMPT

V8_NEGSHOT = ExtractionVersion(
    name="v8-negshot",
    description="v7 (v4+temp0) + negative few-shot pour neutraliser les FP",
    temperature=0.0,
    system_prompt=_V8_SYSTEM_LLAMA,
    system_prompt_by_model={
        "qwen3": _V8_SYSTEM_QWEN,
        "llama": _V8_SYSTEM_LLAMA,
    },
    facts_prompt=_V8_FACTS_PROMPT,
    entity_prompt=_V8_ENTITY_PROMPT,
    chunk_by_paragraph=True,
    max_chunk_words=800,
)

_VERSIONS_V8: dict[str, ExtractionVersion] = {
    "v8-negshot": V8_NEGSHOT,
}
