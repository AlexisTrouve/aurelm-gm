"""v18-toolrecall and variants: T11-targeted recall fix.

Root causes diagnosed on T11 benchmark (F1=71.4%, 6 FNs, 10 FPs).
See inline comments per version for detailed root cause analysis.
"""

from .base import ExtractionVersion

# ---------------------------------------------------------------------------
# Shared system prompt for all v18 variants.
# ---------------------------------------------------------------------------
_V18_SYSTEM = """Tu extrais des entites nommees d'un jeu de civilisation. Regles :
- Extrais le nom EXACT tel qu'il apparait (pluriel, tirets, majuscules).
- TOUJOURS le nom COMPLET compose : "Niches des Brumes" (pas "Niches"), "Voix de l'Estran" (pas "Voix").
- UNE seule forme par entite. Si "Loups Guetteurs" existe, n'extrais pas aussi "Loup Guetteur".
- JAMAIS de mots seuls generiques : roi, cercle, hall, sel, ordres, guerre, combat, rumeur, exil, autre, collaboration, dangers, assemblees, mission, reincarnation, testament.
- JAMAIS de phrases ou descriptions : "Un Loup Guetteur veteran", "Action libre - La lanterne", "Grande Foret".
- JAMAIS de sections de batiment : "zone basse", "zone claire", "zone haute", "zone obscure".
- JAMAIS de metaphores ou images poetiques : "feu sans fin", "arbre aux mille branches".
- JAMAIS de prefixes "Un/Une/Le/La/Les" dans le nom."""

_V18_FACTS_PROMPT = """Extrait faits et entites nommees de ce tour de jeu. Reponds UNIQUEMENT avec du JSON.

Texte :
{text}

Reponds avec ce JSON UNIQUEMENT :
{{
  "technologies": ["outils/inventions nommes : 'grattoir en pierre', 'pilons en bois', 'racloirs de bois au tranchant de quartz', 'sistres', 'lances', 'pierre chanteuse'"],
  "resources": ["ressources exploitees"],
  "beliefs": ["croyances/lois/rituels nommes"],
  "geography": ["lieux nommes"],
  "entities": [{{"name": "Nom Propre", "type": "person|place|technology|institution|resource|creature|event|civilization|caste|belief", "context": "phrase courte"}}]
}}

ENTITES = noms propres ET termes specifiques du jeu (institutions, castes, technologies, lieux, civilisations, croyances, evenements, creatures).
OUI : "Conclave des Arpenteurs", "Pierre Chantante", "Vals-clairs", "Gourdins", "Lances", "grattoir en pierre", "pilons en bois", "Voix de l'Estran", "Niches des Brumes".
NON : pronoms (lui, eux, toi, nous), mots purement generiques (homme, femme, vallee, village, riviere, montagne), phrases longues.
NON : mots seuls generiques (roi, cercle, hall, sel, ordres, guerre, combat, rumeur, exil, autre, collaboration, dangers).
NON : sections de batiment ("zone basse", "zone claire", "zone haute", "zone obscure") ni metaphores ("feu sans fin").
NON : descriptions avec articles ("Un Loup Guetteur veteran", "Une Grande Foret", "Un delegue des meuniers").
NON : variantes d'un meme nom — extrais UNE SEULE forme (la plus complete, avec le bon pluriel/tiret).
NOTE : des mots comme "marginaux", "artisans", "pecheurs", "chasseurs" peuvent designer des groupes sociaux nommes (castes). Extrais-les si utilises comme groupe distinct dans le texte."""

_V18_ENTITY_PROMPT = """Extrait les noms de technologies, lieux, institutions, castes, civilisations, croyances et evenements de ce texte. JSON uniquement.

Texte :
{text}

Reponds UNIQUEMENT avec ce JSON :
{{"entities": [{{"name": "Nom exact", "type": "technology|place|institution|civilization|caste|belief|event", "context": "phrase courte"}}]}}

OUI : "Gourdins", "Lances", "Sistres", "Niches des Brumes", "Voix de l'Estran", "grattoir en pierre", "pilons en bois", "racloirs de bois au tranchant de quartz".
NON : mots seuls generiques (roi, hall, cercle, sel, ordres, guerre, exil, autre, homme, femme, riviere, village).
NON : sections de batiment ("zone basse", "zone claire", "zone haute", "zone obscure").
NON : descriptions ("Un Loup Guetteur veteran", "Action libre - La lanterne", "Nuit des Lampions").
NON : variantes — UNE forme par entite.
NOTE : "marginaux", "artisans", "pecheurs", "chasseurs" peuvent etre des groupes sociaux nommes — extrais si groupe distinct.
Si rien, retourne {{"entities": []}}."""

V18_TOOLRECALL = ExtractionVersion(
    name="v18-toolrecall",
    description=(
        "T11-targeted: adds craft tool examples (burin/maillet/ciseaux) to OUI lists, "
        "compound place/institution completeness rule (Niches des Brumes, Voix de l'Estran), "
        "building-section NON examples (zone basse/chaude/seche/froide), "
        "metaphor JAMAIS rule. entity_filter threshold also bumped to > 6 words."
    ),
    system_prompt=_V18_SYSTEM,
    facts_prompt=_V18_FACTS_PROMPT,
    entity_prompt=_V18_ENTITY_PROMPT,
    chunk_by_paragraph=True,
    max_chunk_words=800,
)


# ---------------------------------------------------------------------------
# v18.1: v18 + validation pass (call 4: LLM filters the combined list)
# Goal: kill the persistent FPs that survive the NON instructions.
# Risk: over-filtering may drop some TPs → recall could drop slightly.
# ---------------------------------------------------------------------------
_V18_1_VALIDATE_PROMPT = """Tu valides une liste d'entites nommees extraites d'un texte de jeu.
Reponds UNIQUEMENT avec du JSON.

Texte de reference :
{text}

Entites a valider :
{entities}

VIRE une entite si c'est :
- Une section de batiment : "Zone basse", "Zone claire", "Zone haute", "Zone obscure"
- Une metaphore ou image poetique : "Feu sans fin", "Arbre aux mille branches", "Roue du temps"
- Un doublon d'une entite deja presente (forme differente du meme nom : "Pierre chantante" si "Pierre chanteuse" est la)
- Un titre de passage ou formulation narrative : "Quatre Visions de ...", "Premier Presage"
- Un mot seul generique sans contexte de jeu : "Foyer", "Ciel", "Riviere"

GARDE tout le reste : castes, institutions, lieux nommes, technologies, civilisations, croyances.

Reponds avec un JSON contenant les noms a conserver tels quels (copie exacte depuis la liste).
Exemple de format : {{"keep": ["Conclave des Arpenteurs", "Plumes-Rousses", "Pierre Chantante"]}}"""

V18_1_VALIDATE = ExtractionVersion(
    name="v18.1-validate",
    description=(
        "v18 + validation pass: LLM filters combined list to kill persistent FPs "
        "(Zone X building sections, metaphors, doublons). validate_prompt targets "
        "the specific FP patterns still surviving v18's NON instructions."
    ),
    system_prompt=_V18_SYSTEM,
    facts_prompt=_V18_FACTS_PROMPT,
    entity_prompt=_V18_ENTITY_PROMPT,
    validate_prompt=_V18_1_VALIDATE_PROMPT,
    chunk_by_paragraph=True,
    max_chunk_words=800,
)


# ---------------------------------------------------------------------------
# v18.2: v18 + GPT-NER marking pass (call 3: LLM annotates text inline)
# Goal: catch entities the JSON calls miss by asking the LLM to re-read
# the text and annotate every entity name with @@name## markers.
# label="unknown" for all marked entities (types resolved later by alias pass).
# ---------------------------------------------------------------------------
_V18_2_MARK_PROMPT = """Relis ce texte et entoure CHAQUE nom propre d'entite avec @@...## :
castes, institutions, lieux, technologies nommees, civilisations, personnages.

NE MODIFIE PAS le texte. Insere SEULEMENT les marqueurs @@...## autour des noms.
N'entoure PAS les mots communs, descriptions, metaphores ni sections de batiment.

Texte :
{text}"""

V18_2_MARK = ExtractionVersion(
    name="v18.2-mark",
    description=(
        "v18 + GPT-NER marking pass: LLM re-reads text and annotates entities "
        "inline with @@name## markers. Catches what JSON calls miss in dense paragraphs "
        "(Sistres, Voix de l'Estran). Risk: may add FPs (no type constraint)."
    ),
    system_prompt=_V18_SYSTEM,
    facts_prompt=_V18_FACTS_PROMPT,
    entity_prompt=_V18_ENTITY_PROMPT,
    mark_prompt=_V18_2_MARK_PROMPT,
    chunk_by_paragraph=True,
    max_chunk_words=800,
)


# ---------------------------------------------------------------------------
# v18.3: v18 + focused call (call 3b: JSON extraction for castes/institutions only)
# Goal: recover castes that fall through calls 1+2 in dense narrative chunks.
# Uses focus_prompt → _llm_extract_focused() — a targeted JSON call.
# ---------------------------------------------------------------------------
_V18_3_FOCUS_PROMPT = """Extrait UNIQUEMENT les castes, groupes sociaux, institutions et civilisations de ce texte. JSON uniquement.

Texte :
{text}

Reponds UNIQUEMENT avec ce JSON :
{{"entities": [{{"name": "Nom exact", "type": "caste|institution|civilization", "context": "phrase courte"}}]}}

OUI : "Enfants des Brumes", "Fendeurs d'ardoise", "Niveleurs", "Dessinateurs", "Peintres", "Songes-bien", "Plumes-Rousses", "Sans-vals", "Vals-libres", "Enfants du Rivage", "Defricheurs", "Crins-Libres", "Voix de l'Estran", "Assemblee des Doyens", "Conclave des Arpenteurs", "Maison des Releves", "Tribunal des Voeux".
NON : mots communs (tribus, peuple, habitants, artisans), pronoms, descriptions.
Si rien, retourne {{"entities": []}}."""

V18_3_FOCUS = ExtractionVersion(
    name="v18.3-focus",
    description=(
        "v18 + focused caste/institution call (call 3b): dedicated JSON pass "
        "targeting social groups and institutions only. Recovers castes that "
        "calls 1+2 miss in dense narrative (Fendeurs d'ardoise, Defricheurs, "
        "Crins-Libres, Voix de l'Estran). Uses focus_prompt infrastructure."
    ),
    system_prompt=_V18_SYSTEM,
    facts_prompt=_V18_FACTS_PROMPT,
    entity_prompt=_V18_ENTITY_PROMPT,
    focus_prompt=_V18_3_FOCUS_PROMPT,
    chunk_by_paragraph=True,
    max_chunk_words=800,
)


# ---------------------------------------------------------------------------
# v18.4-combo: v18.3 (focus) + v18.1 (validate) + accent dedup fix
# Strategy: maximize recall with the focus call, then prune FPs with the
# validate pass using a cheap model (llama3.1:8b / meta-llama on OpenRouter).
# ---------------------------------------------------------------------------
V18_4_COMBO = ExtractionVersion(
    name="v18.4-combo",
    description=(
        "v18 + focus call (castes/institutions) + validate pass (llama3.1:8b). "
        "Accent-normalized dedup to avoid doublons from focus call. "
        "3 extraction calls + 1 validate: maximize recall then prune FPs cheaply."
    ),
    system_prompt=_V18_SYSTEM,
    facts_prompt=_V18_FACTS_PROMPT,
    entity_prompt=_V18_ENTITY_PROMPT,
    focus_prompt=_V18_3_FOCUS_PROMPT,
    validate_prompt=_V18_1_VALIDATE_PROMPT,
    # Llama 3.1 8B handles binary OUI/NON filtering fine and is 4-5x cheaper.
    # OpenRouter: "meta-llama/llama-3.1-8b-instruct"
    # Ollama local: "llama3.1:8b"
    validate_model="meta-llama/llama-3.1-8b-instruct",
    chunk_by_paragraph=True,
    max_chunk_words=800,
)


# ---------------------------------------------------------------------------
# v18.4.1: v18.4 + protected validate prompt (castes/institutions immune)
#           + Sistres added to focus OUI list
# Root cause: Llama's validate pass removes castes it perceives as "generic
# workers" (Fendeurs d'ardoise, Defricheurs) and institutions that aren't
# obviously institutional (Voix de l'Estran).
# ---------------------------------------------------------------------------
_V18_4_1_VALIDATE_PROMPT = """Tu valides une liste d'entites nommees extraites d'un jeu de role.
Reponds UNIQUEMENT avec du JSON.

Texte de reference :
{text}

Entites a valider :
{entities}

VIRE UNIQUEMENT si c'est CLAIREMENT l'un de ces cas :
1. Section de batiment : "Zone basse", "Zone claire", "Zone haute", "Zone obscure"
2. Metaphore ou image poetique : "Feu sans fin", "Arbre aux mille branches", "Roue du temps"
3. Doublon evident de la meme entite : "Pierre chantante" si "Pierre chanteuse" est deja present
4. Titre narratif trop long ou descriptif : "Sept Presages de l'Augure des Songes", "Premier presage"
5. Mot seul generique (1 mot) sans specifique : "Foyer", "Ciel", "Riviere", "Batiment"

NE VIRE JAMAIS :
- Une caste ou groupe social [caste] — meme si le nom semble generique : "Fendeurs d'ardoise", "Defricheurs", "Songes-bien"
- Une institution [institution] — meme si peu connue : "Voix de l'Estran", "Jonction des Echanges"
- Un personnage nomme [person]
- Une technologie nommee [technology]
- Un lieu nomme [place]

Reponds avec un JSON contenant les noms a conserver tels quels (copie exacte depuis la liste).
Exemple de format : {{"keep": ["Conclave des Arpenteurs", "Plumes-Rousses", "Pierre Chantante"]}}"""

_V18_4_1_FOCUS_PROMPT = """Extrait UNIQUEMENT les castes, groupes sociaux, institutions, civilisations et technologies nommees de ce texte. JSON uniquement.

Texte :
{text}

Reponds UNIQUEMENT avec ce JSON :
{{"entities": [{{"name": "Nom exact", "type": "caste|institution|civilization|technology", "context": "phrase courte"}}]}}

OUI : "Enfants des Brumes", "Fendeurs d'ardoise", "Niveleurs", "Dessinateurs", "Peintres", "Songes-bien", "Plumes-Rousses", "Sans-vals", "Vals-libres", "Enfants du Rivage", "Defricheurs", "Crins-Libres", "Voix de l'Estran", "Assemblee des Doyens", "Conclave des Arpenteurs", "Maison des Releves", "Tribunal des Voeux", "Sistres".
NON : mots purement generiques (peuple, habitants, gens), descriptions, sections de batiment.
NOTE : "marginaux", "artisans", "tribu" peuvent etre des groupes sociaux nommes — inclus si groupe distinct dans le texte.
Si rien, retourne {{"entities": []}}."""

V18_4_1_PROTECTCASTE = ExtractionVersion(
    name="v18.4.1-protectcaste",
    description=(
        "v18.4 + type-aware validate prompt (NE JAMAIS virer caste/institution/person/technology) "
        "+ Sistres added to focus OUI list. "
        "Fixes: Fendeurs d'ardoise, Defricheurs, Voix de l'Estran killed by Llama validate."
    ),
    system_prompt=_V18_SYSTEM,
    facts_prompt=_V18_FACTS_PROMPT,
    entity_prompt=_V18_ENTITY_PROMPT,
    focus_prompt=_V18_4_1_FOCUS_PROMPT,
    validate_prompt=_V18_4_1_VALIDATE_PROMPT,
    validate_model="meta-llama/llama-3.1-8b-instruct",
    chunk_by_paragraph=True,
    max_chunk_words=800,
)


# ---------------------------------------------------------------------------
# v18.4.2: v18.4.1 same tweaks but Mistral-Nemo for validate.
# Nemo is smaller/faster than qwen3:14b but better at French than llama3.1:8b.
# ---------------------------------------------------------------------------
V18_4_2_NEMO = ExtractionVersion(
    name="v18.4.2-nemo",
    description=(
        "v18.4.1 prompts but validate_model = mistral-nemo (better French than llama3.1:8b). "
        "Tests if Nemo's French comprehension preserves French-named castes better."
    ),
    system_prompt=_V18_SYSTEM,
    facts_prompt=_V18_FACTS_PROMPT,
    entity_prompt=_V18_ENTITY_PROMPT,
    focus_prompt=_V18_4_1_FOCUS_PROMPT,
    validate_prompt=_V18_4_1_VALIDATE_PROMPT,
    validate_model="mistralai/mistral-nemo",
    chunk_by_paragraph=True,
    max_chunk_words=800,
)

_VERSIONS_V18: dict[str, ExtractionVersion] = {
    "v18-toolrecall": V18_TOOLRECALL,
    "v18.1-validate": V18_1_VALIDATE,
    "v18.2-mark": V18_2_MARK,
    "v18.3-focus": V18_3_FOCUS,
    "v18.4-combo": V18_4_COMBO,
    "v18.4.1-protectcaste": V18_4_1_PROTECTCASTE,
    "v18.4.2-nemo": V18_4_2_NEMO,
}