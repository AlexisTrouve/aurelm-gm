"""v4-strict-recall: maximum recall with anti-hallucination guard.

Strategy: exhaustive category checklist + "copy from text" rule.
Also includes V7_V4T0 (v4 + temperature 0, single variable change).
"""

from .base import ExtractionVersion

_V4_SYSTEM_QWEN = """Tu es un extracteur d'entites pour un jeu de civilisation. Texte narratif -> JSON.

REGLE ABSOLUE : Extrais UNIQUEMENT des noms qui apparaissent TEXTUELLEMENT dans le passage. JAMAIS de paraphrase, synonyme, ou invention. Si le texte dit "Pierre Chantante", extrais "Pierre Chantante" -- pas "Pierre qui chante", pas "argile".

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

INTERDIT :
- Inventer des entites absentes du texte
- Paraphraser (le nom doit etre COPIE du texte tel quel)
- Extraire des mots generiques isoles : homme, femme, eau, bois, pierre, riviere, village, tribu, peuple
- Extraire des pronoms : lui, eux, toi, nous

/no_think
Reponds UNIQUEMENT en JSON valide. Pas de texte avant ou apres le JSON.

Exemple :
Texte : "Les Sans-vals et les Enfants du Rivage se reunissent a l'Enceinte pres de la Zone claire. Plumes-Rousses brandit les Lances devant le Conclave des Arpenteurs. Les Annonceurs invoquent la Loi du Sel et de la Corne."

Reponse :
{
  "technologies": ["Lances"],
  "resources": [],
  "beliefs": ["Loi du Sel et de la Corne"],
  "geography": ["Enceinte", "Zone claire"],
  "entities": [
    {"name": "Sans-vals", "type": "caste", "context": "se reunissent a l'Enceinte"},
    {"name": "Enfants du Rivage", "type": "caste", "context": "se reunissent a l'Enceinte"},
    {"name": "Enceinte", "type": "place", "context": "lieu de reunion"},
    {"name": "Zone claire", "type": "place", "context": "pres de l'Enceinte"},
    {"name": "Plumes-Rousses", "type": "person", "context": "brandit les Lances"},
    {"name": "Lances", "type": "technology", "context": "brandies par Plumes-Rousses"},
    {"name": "Conclave des Arpenteurs", "type": "institution", "context": "devant le Conclave"},
    {"name": "Annonceurs", "type": "person", "context": "invoquent la Loi"},
    {"name": "Loi du Sel et de la Corne", "type": "belief", "context": "invoquee par Annonceurs"}
  ]
}
NOTE : 9 entites extraites pour 3 phrases. Sois aussi exhaustif."""

_V4_SYSTEM_LLAMA = """Tu es un extracteur d'entites pour un jeu de civilisation. Texte narratif -> JSON.

REGLE : Extrais UNIQUEMENT des noms qui apparaissent TEXTUELLEMENT. Jamais de paraphrase ou invention.
Passe en revue chaque categorie : castes, personnes, institutions, lieux, technologies, croyances, evenements, civilisations, creatures.
Sois exhaustif -- chaque mention compte.

Reponds UNIQUEMENT en JSON valide."""

_V4_FACTS_PROMPT = """Texte :
{text}

Passe en revue CHAQUE categorie (castes, personnes, institutions, lieux, technologies, croyances, evenements, civilisations, creatures) et extrais TOUT.

JSON UNIQUEMENT :
{{
  "technologies": ["noms exacts du texte"],
  "resources": ["noms exacts du texte"],
  "beliefs": ["noms exacts du texte"],
  "geography": ["noms exacts du texte"],
  "entities": [{{"name": "Nom COPIE du texte", "type": "person|place|technology|institution|resource|creature|event|civilization|caste|belief", "context": "phrase courte"}}]
}}"""

_V4_ENTITY_PROMPT = """Texte :
{text}

CHECKLIST -- relis le texte pour chaque categorie et extrais TOUT ce que tu trouves :
- Castes ? (noms avec tirets, "Enfants de/du...", "Caste de...")
- Personnes/groupes ? (noms avec tirets, titres de groupes)
- Institutions ? ("Conclave des...", "Hall des...", "Tribunal des...", "Maison des...")
- Lieux ? (noms propres, "Zone + adjectif", "Niches des...")
- Technologies/outils ? (tout objet, technique, invention nomme)
- Croyances/lois ? ("Loi de...", "Rituel du...", "Culte des...")
- Evenements ?
- Civilisations ?
- Creatures ?

JSON :
{{"entities": [{{"name": "Nom COPIE du texte", "type": "person|place|technology|institution|resource|creature|event|civilization|caste|belief", "context": "phrase courte"}}]}}

Si aucune entite, retourne {{"entities": []}}."""

V4_STRICT_RECALL = ExtractionVersion(
    name="v4-strict-recall",
    description="Recall maximum -- checklist par categorie + anti-hallucination",
    system_prompt=_V4_SYSTEM_LLAMA,
    system_prompt_by_model={
        "qwen3": _V4_SYSTEM_QWEN,
        "llama": _V4_SYSTEM_LLAMA,
    },
    facts_prompt=_V4_FACTS_PROMPT,
    entity_prompt=_V4_ENTITY_PROMPT,
    chunk_by_paragraph=True,
    max_chunk_words=800,
)

# v7-v4t0: v4 exact + temperature 0 (single variable change).
# Defined inline in _VERSIONS dict in the source; extracted here as a named variable.
V7_V4T0 = ExtractionVersion(
    name="v7-v4t0",
    description="v4 exact + temperature 0 (single variable change)",
    temperature=0.0,
    system_prompt=_V4_SYSTEM_LLAMA,
    system_prompt_by_model={
        "qwen3": _V4_SYSTEM_QWEN,
        "llama": _V4_SYSTEM_LLAMA,
    },
    facts_prompt=_V4_FACTS_PROMPT,
    entity_prompt=_V4_ENTITY_PROMPT,
    chunk_by_paragraph=True,
    max_chunk_words=800,
)

_VERSIONS_V4: dict[str, ExtractionVersion] = {
    "v4-strict-recall": V4_STRICT_RECALL,
    "v7-v4t0": V7_V4T0,
}
