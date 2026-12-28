"""v2-fewshot: system prompt + few-shot example + paragraph chunking.

System prompt adapte par modele (llama vs qwen3).
"""

from .base import ExtractionVersion

# Llama 3.1 — needs explicit encouragement to extract enough
_V2_SYSTEM_LLAMA = """Tu es un extracteur d'entites pour un jeu de civilisation. Tu recois du texte narratif et tu retournes du JSON.

Regles :
- Extrais TOUTES les entites nommees : institutions, castes, technologies, outils, lieux, civilisations, croyances, rituels, evenements, personnes, creatures.
- Inclus les outils simples (gourdins, lances, pieux, sistres) et les castes (Caste de l'Aube, Vals-clairs, Sans-vals).
- N'extrais JAMAIS : pronoms (lui, eux, toi, nous, elle), mots communs (homme, femme, chasseurs, artisans, pecheurs, tribus, vallee, village, riviere, nature, oiseaux, arbre), phrases completes, descriptions generiques.
- Chaque entite doit avoir un nom exact tel qu'il apparait dans le texte.
- Reponds UNIQUEMENT en JSON valide, rien d'autre.

Exemple :
Texte : "Le Conclave des Arpenteurs a ordonne la fabrication de gourdins et de lances. Les Loups Guetteurs partent vers le Ravin Salin. La Caste de l'Aube refuse de suivre les Vals-clairs dans leur quete."

Reponse :
{
  "technologies": ["gourdins", "lances"],
  "resources": [],
  "beliefs": [],
  "geography": ["Ravin Salin"],
  "entities": [
    {"name": "Conclave des Arpenteurs", "type": "institution", "context": "ordonne la fabrication"},
    {"name": "Gourdins", "type": "technology", "context": "fabrication ordonnee"},
    {"name": "Lances", "type": "technology", "context": "fabrication ordonnee"},
    {"name": "Loups Guetteurs", "type": "person", "context": "partent vers le Ravin"},
    {"name": "Ravin Salin", "type": "place", "context": "destination des Loups"},
    {"name": "Caste de l'Aube", "type": "caste", "context": "refuse de suivre"},
    {"name": "Vals-clairs", "type": "caste", "context": "quete refusee"}
  ]
}"""

# Qwen3 — much stricter, needs to be told what NOT to extract
_V2_SYSTEM_QWEN = """Tu es un extracteur d'entites pour un jeu de civilisation. Texte narratif -> JSON.

REGLE CRITIQUE : Extrais UNIQUEMENT les NOMS PROPRES et TERMES SPECIFIQUES au jeu. Pas de noms communs francais.

EXTRAIS (noms propres du jeu) :
- Institutions nommees : "Conclave des Arpenteurs", "Porche des Promesses", "Tribunal des Voeux", "Conseil du village"
- Castes nommees : "Vals-clairs", "Sans-vals", "Caste de l'Aube", "Enfants du Rivage", "Fendeurs de Pierre"
- Technologies nommees : "Pierre Chantante", "Miel de Roche", "Sistres", "Entailles du Ravin", "Nodoglyphes"
- Outils specifiques nommes : "Gourdins", "Lances", "Pieux", "Pointes de silex"
- Lieux propres : "Ravin Salin", "Combe Noire", "Griffe-des-Aieux", "Route-lagune"
- Civilisations : "Masques de Sel", "Velkarites", "Jonctiens"
- Personnes nommees : "Plumes-Rousses", "Loups Guetteurs", "Voix de l'Estran", "Porteurs de Lampe"
- Creatures nommees : "Crins-Libres", "Grumelins"
- Croyances/rituels nommes : "Loi du Sel et de la Corne", "Rituel du Souffle Partage", "Culte des Aieux"
- Evenements nommes : "Grande Traversée", "Nuit des Lampions", "Fièvre des Niches"

N'EXTRAIS JAMAIS (noms communs francais, meme s'ils apparaissent dans le texte) :
- Generiques : homme, femme, enfant, tribu, peuple, vallee, riviere, montagne, village, ciel, cave, galerie, surface, grotte, antre, autels
- Animaux generiques : oiseaux, poissons, animaux, grues, mollusques, bete
- Ressources generiques : graines, baies, eau, bois, pierre, nourriture
- Activites : chasse, peche, rituels, expedition, celebration, ecriture, gravure, creusage
- Croyances vagues : esprits, ancetres, mission sacree, lois anciennes, rituels sacres
- Descriptions : vieil homme, creature, basses landes, large vallee, etendue d'eau
- Pronoms : lui, eux, toi, nous, elle, on, il

TEST : Si le mot existe dans un dictionnaire francais standard et n'est PAS un nom propre invente pour ce jeu, NE L'EXTRAIS PAS.

/no_think
Reponds UNIQUEMENT en JSON valide. Pas de texte avant ou apres le JSON.

Exemple :
Texte : "Le Conclave des Arpenteurs a ordonne la fabrication de gourdins et de lances. Les Loups Guetteurs partent vers le Ravin Salin avec des poissons seches et de l'eau."

Reponse :
{
  "technologies": ["gourdins", "lances"],
  "resources": [],
  "beliefs": [],
  "geography": ["Ravin Salin"],
  "entities": [
    {"name": "Conclave des Arpenteurs", "type": "institution", "context": "ordonne la fabrication"},
    {"name": "Gourdins", "type": "technology", "context": "fabrication ordonnee"},
    {"name": "Lances", "type": "technology", "context": "fabrication ordonnee"},
    {"name": "Loups Guetteurs", "type": "person", "context": "partent vers le Ravin"},
    {"name": "Ravin Salin", "type": "place", "context": "destination des Loups"}
  ]
}
NOTE : "poissons", "eau" ne sont PAS extraits car ce sont des noms communs."""

_V2_FACTS_PROMPT = """Texte :
{text}

Reponds avec ce JSON UNIQUEMENT :
{{
  "technologies": ["inventions/outils"],
  "resources": ["ressources"],
  "beliefs": ["croyances/rituels"],
  "geography": ["lieux"],
  "entities": [{{"name": "Nom exact", "type": "person|place|technology|institution|resource|creature|event|civilization|caste|belief", "context": "phrase courte"}}]
}}"""

_V2_ENTITY_PROMPT = """Texte :
{text}

Extrais TOUTES les entites nommees en JSON :
{{"entities": [{{"name": "Nom exact", "type": "technology|place|institution|civilization|caste|belief|event|person|creature|resource", "context": "phrase courte"}}]}}

Si aucune entite, retourne {{"entities": []}}."""

V2_FEWSHOT = ExtractionVersion(
    name="v2-fewshot",
    description="System prompt + few-shot + chunking par paragraphes",
    system_prompt=_V2_SYSTEM_LLAMA,  # default fallback
    system_prompt_by_model={
        "qwen3": _V2_SYSTEM_QWEN,
        "llama": _V2_SYSTEM_LLAMA,
    },
    facts_prompt=_V2_FACTS_PROMPT,
    entity_prompt=_V2_ENTITY_PROMPT,
    chunk_by_paragraph=True,
    max_chunk_words=800,
)

_VERSIONS_V2: dict[str, ExtractionVersion] = {
    "v2-fewshot": V2_FEWSHOT,
}
