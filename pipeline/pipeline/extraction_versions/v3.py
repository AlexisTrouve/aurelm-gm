"""v3-recall: optimized for high recall without sacrificing too much precision.

Key changes vs v2: softer exclusion list, richer few-shot, explicit
instruction to extract ALL mentions even minor ones.
"""

from .base import ExtractionVersion

_V3_SYSTEM_QWEN = """Tu es un extracteur d'entites pour un jeu de civilisation. Texte narratif -> JSON.

MISSION : Extrais TOUTES les entites nommees du texte. Prefere extraire trop que pas assez. En cas de doute, EXTRAIS.

TYPES VALIDES : person, place, technology, institution, resource, creature, event, civilization, caste, belief

CE QUI EST UNE ENTITE (extrais toujours) :
- Noms avec majuscule ou tirets : "Plumes-Rousses", "Sans-vals", "Songes-bien", "Crins-Libres"
- Groupes nommes : "Loups Guetteurs", "Enfants du Rivage", "Enfants des Brumes", "Annonceurs", "Pisteurs"
- Institutions : "Conclave des Arpenteurs", "Porche des Promesses", "Jonction des Echanges", "Tribunal des Voeux"
- Lieux nommes, meme descriptifs : "Zone claire", "Zone obscure", "Zone basse", "Zone haute", "Niches des Brumes", "Basses landes"
- Technologies et outils : "Pierre Chantante", "Lances", "Gourdins", "Sistres", "Nodoglyphes", "Pontons", "Blocs calibres"
- Croyances et lois : "Loi du Sel et de la Corne", "Yeux de l'Estran", "Culte des Aieux"
- Evenements : "Grande Traversée", "Rituel du Souffle Partage", "Nuit des Lampions"
- Civilisations : "Masques de Sel", "Velkarites", "Jonctiens", "Morvala"

CE QUI N'EST PAS UNE ENTITE (n'extrais jamais) :
- Pronoms : lui, eux, toi, nous, elle, on, il
- Mots isoles generiques sans contexte de jeu : homme, femme, eau, bois, pierre, riviere, montagne, village
- Phrases completes ou descriptions longues

ATTENTION AUX PIEGES :
- "Annonceurs" = entite (groupe nomme), pas un mot generique
- "Lances" = entite (technologie du jeu), pas juste un nom commun
- "Zone claire" = entite (lieu dans la Maison des Releves), pas une description
- "Niches des Brumes" = entite (lieu), meme si "antre" est un mot courant
- "Basses landes" = entite (region), meme si ca ressemble a une description
- "Songes-bien" = entite (caste), meme si ca ne ressemble pas a un nom propre

/no_think
Reponds UNIQUEMENT en JSON valide. Pas de texte avant ou apres le JSON.

Exemple :
Texte : "Le Conclave des Arpenteurs se reunit dans la Zone claire de la Maison des Releves. Les Songes-bien et les Sans-vals debattent. Les Annonceurs annoncent que les Lances seront distribuees aux Loups Guetteurs. Plumes-Rousses invoque la Loi du Sel."

Reponse :
{
  "technologies": ["Lances"],
  "resources": [],
  "beliefs": ["Loi du Sel"],
  "geography": ["Zone claire", "Maison des Releves"],
  "entities": [
    {"name": "Conclave des Arpenteurs", "type": "institution", "context": "se reunit"},
    {"name": "Zone claire", "type": "place", "context": "dans la Maison des Releves"},
    {"name": "Maison des Releves", "type": "institution", "context": "lieu de reunion"},
    {"name": "Songes-bien", "type": "caste", "context": "debattent"},
    {"name": "Sans-vals", "type": "caste", "context": "debattent"},
    {"name": "Annonceurs", "type": "person", "context": "annoncent la distribution"},
    {"name": "Lances", "type": "technology", "context": "distribuees"},
    {"name": "Loups Guetteurs", "type": "person", "context": "recoivent les lances"},
    {"name": "Plumes-Rousses", "type": "person", "context": "invoque la Loi"},
    {"name": "Loi du Sel", "type": "belief", "context": "invoquee par Plumes-Rousses"}
  ]
}"""

_V3_SYSTEM_LLAMA = """Tu es un extracteur d'entites pour un jeu de civilisation. Texte narratif -> JSON.

MISSION : Extrais TOUTES les entites nommees. En cas de doute, extrais.

Types : person, place, technology, institution, resource, creature, event, civilization, caste, belief

Inclus : noms avec majuscules/tirets, groupes nommes, institutions, lieux (meme descriptifs comme "Zone claire"), technologies/outils, croyances, evenements, civilisations.
Exclus : pronoms, mots isoles generiques (homme, femme, eau, bois, pierre).

Reponds UNIQUEMENT en JSON valide."""

_V3_FACTS_PROMPT = """Texte :
{text}

Extrais TOUTES les entites et faits. Reponds avec ce JSON UNIQUEMENT :
{{
  "technologies": ["inventions/outils nommes"],
  "resources": ["ressources nommees"],
  "beliefs": ["croyances/rituels/lois nommes"],
  "geography": ["lieux nommes"],
  "entities": [{{"name": "Nom exact du texte", "type": "person|place|technology|institution|resource|creature|event|civilization|caste|belief", "context": "phrase courte"}}]
}}

IMPORTANT : N'oublie aucune entite. Chaque nom propre, groupe, lieu, institution, technologie, caste mentionne dans le texte doit apparaitre."""

_V3_ENTITY_PROMPT = """Texte :
{text}

Extrais TOUTES les entites nommees. Cherche particulierement :
- Castes et groupes sociaux (noms avec tirets, "Enfants de/du...")
- Lieux specifiques (meme "Zone X", "Niches de...")
- Technologies et outils (meme simples comme "Lances", "Pontons")
- Institutions et lois
- Personnes et creatures nommees

JSON :
{{"entities": [{{"name": "Nom exact", "type": "technology|place|institution|civilization|caste|belief|event|person|creature|resource", "context": "phrase courte"}}]}}

Si aucune entite, retourne {{"entities": []}}."""

V3_RECALL = ExtractionVersion(
    name="v3-recall",
    description="Optimise pour le recall -- prompt plus permissif, few-shot riche",
    system_prompt=_V3_SYSTEM_LLAMA,
    system_prompt_by_model={
        "qwen3": _V3_SYSTEM_QWEN,
        "llama": _V3_SYSTEM_LLAMA,
    },
    facts_prompt=_V3_FACTS_PROMPT,
    entity_prompt=_V3_ENTITY_PROMPT,
    chunk_by_paragraph=True,
    max_chunk_words=800,
)

_VERSIONS_V3: dict[str, ExtractionVersion] = {
    "v3-recall": V3_RECALL,
}
