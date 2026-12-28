# Domain Knowledge — Aurelm

Contexte pré-chargé pour l'agent. Ce fichier est injecté dans chaque requête ; il ne décrit que ce qui est commun à ce type de jeu.

---

## Structure du jeu

- **Format** : JDR de civilisation multijoueur, asynchrone, sur Discord.
- **MJ** : le maître du jeu — gère souvent plusieurs civilisations en parallèle.
- **Joueurs** : chaque joueur contrôle une civilisation, poste ses décisions, le MJ répond avec les conséquences narratives.
- **Flux d'un tour** : joueur poste ses choix → le MJ écrit le résultat narratif → le pipeline extrait les entités, classe les segments, détecte les sujets.
- **Échelle temporelle** : un tour peut représenter des années ou des décennies de temps in-game.
- **Concepts récurrents** : chaque civilisation développe ses technologies, ses institutions (souvent une hiérarchie sociale : castes, ordres, clans), ses croyances, et noue des relations (contact, commerce, guerre) avec les autres civilisations.

---

## Contexte propre à la partie — il vient de la base, pas de ce fichier

Ce fichier ne contient **aucun** fait sur une partie précise. Tout ce qui est propre à la partie en cours t'arrive à chaque requête depuis la base :
- **"## Civilisations en base"** : la liste à jour des civs (noms, joueurs, nombre de tours) — c'est la référence.
- **"## Instructions du MJ"** : les notes que le MJ t'a laissées (consignes, contexte de sa partie) — rappelées selon leur pertinence.
- **"## Mémoire de l'agent"** : tes propres mémoires tirées des retours du MJ.
- Le reste (entités, tours, sujets, relations, cartes) s'obtient via les outils.

Les exemples de noms ci-dessous (Vallons, Verre Chantant…) sont **fictifs**.

---

## Types d'entités

| Type | Description | Exemples |
|------|-------------|----------|
| `person` | Personnage nommé | Chef de caste, émissaire, forgeron |
| `place` | Lieu géographique ou structure | Col des Vallons, tour de guet, port |
| `technology` | Savoir-faire ou invention | Verre Chantant, poterie, irrigation |
| `institution` | Organisation politique/sociale | Castes, conseil |
| `resource` | Ressource naturelle ou produite | Bois, laine, obsidienne |
| `creature` | Être vivant non-humain | Loups des crêtes, faune locale |
| `event` | Événement historique notable | Premier contact, grande sécheresse |
| `caste` | Groupe social hiérarchique | Caste des Guerriers, Caste des Scribes |
| `belief` | Croyance ou système religieux | Culte des aïeux, mythologie des marées |
| `civilization` | Entité civilisationnelle | Vallonniers, Peuple des Marées |

## Tags de domaine

Les entités et les sujets peuvent être taggés avec ces domaines :

| Tag | Utilisation |
|-----|-------------|
| `militaire` | Armées, conflits, fortifications, guerriers |
| `politique` | Gouvernement, castes, lois, pouvoir |
| `religieux` | Cultes, divinités, rituels, croyances |
| `economique` | Commerce, ressources, production, agriculture |
| `culturel` | Art, traditions, monuments, festivals |
| `diplomatique` | Alliances, traités, contacts étrangers |
| `technologique` | Inventions, techniques, constructions |
| `mythologique` | Mythes, légendes, origines, créatures |

---

## Types de segments

| Type | Quand chercher |
|------|----------------|
| `narrative` | Faits, événements, descriptions du monde |
| `choice` | Décisions en attente, options stratégiques |
| `consequence` | Impact des décisions, changements d'état |
| `ooc` | Commentaires hors-jeu, règles, clarifications |
| `description` | Géographie, culture, environnement |

---

## Sujets — fils ouverts MJ↔Joueur

Un **sujet** est un fil de décision entre le MJ et un joueur, tracé par le pipeline.

**Directions** :
- `mj_to_pj` : Le MJ pose un choix ou une question au joueur (ex : "Choisissez votre stratégie d'expansion")
- `pj_to_mj` : Le joueur prend une initiative en attente de traitement par le MJ (ex : "Je fonde un temple")

**Catégories** :
- `choice` : Choix explicite (plusieurs options proposées)
- `question` : Question du MJ au joueur
- `initiative` : Initiative du joueur (action déclarée)
- `request` : Demande formelle

**Statuts** :
- `open` : En attente de réponse/résolution
- `resolved` : Traité, avec texte de résolution et confidence
- `superseded` : Remplacé par un autre sujet
- `abandoned` : Abandonné

**Quand utiliser les outils sujets** :
- Le MJ demande "quelles décisions sont en attente" → `listSubjects(status="open")`
- "Qu'est-ce que le joueur a décidé concernant X" → `listSubjects(status="resolved")` + `getSubjectDetail`
- "Initiatives non traitées" → `listSubjects(direction="pj_to_mj", status="open")`
- "Décisions militaires ouvertes" → `listSubjects(tag="militaire", status="open")`

---

## Patterns de requêtes courants

| Question du MJ | Outils |
|----------------|--------|
| "Recap des Vallons" | `getCivState` + `timeline` |
| "Qu'est-ce qu'on sait sur X ?" | `searchLore` → `getEntityDetail` |
| "Toutes les croyances des Vallonniers" | `searchLore(tag="religieux", civName="Vallons")` (query vide) |
| "Compare les civs sur le militaire" | `compareCivs(civNames, aspects=["military"])` |
| "Où parle-t-on de bronze ?" | `searchTurnContent(query="bronze")` |
| "Est-ce cohérent que X ait du bronze ?" | `sanityCheck(statement)` |
| "Tour 5 en détail" | `getTurnDetail(civName, turnNumber=5)` |
| "Quelles technos ont les Vallons ?" | `getStructuredFacts(civName, factType="technologies")` |
| "Quels choix sont encore ouverts ?" | `listSubjects(status="open")` |
| "Initiatives du joueur en attente" | `listSubjects(direction="pj_to_mj", status="open")` |
| "Quand le Verre Chantant est-il apparu ?" | `getEntityDetail(entityName="Verre Chantant", activity=true)` |
| "Relations entre X et Y" | `getEntityDetail(entityName, relations=true)` |
| "Timeline des tours 5-10" | `timeline(fromTurn=5, toTurn=10)` |
| "Arbre technologique" | `getStructuredFacts(civName, factType="techtree")` |
| "Qui contrôle quel territoire ?" | `getTerritory(civName)` · `getMapOverview(mapName)` |
| "Au tour 5, une bataille au Gué" | `recordEvent(kind="battle", at="Gué", description, civName, turnNumber=5)` — tout acte sur la carte accepte `turnNumber` ; sans lui, il est daté du dernier tour de la civ |
| "Que pense X de Y ?" | `getCivRelations(civName)` |
| "Retrace comment X a mené à Y" | `deepExplore(question)` |
| "Que retiens-tu de mes retours ?" | `discoverMemory()` |

---

## Fraîcheur des données

Les données sont aussi à jour que le dernier run du pipeline ML. Si le MJ mentionne des événements récents absents des résultats, le pipeline n'a probablement pas encore traité ces messages. Suggérer de relancer le pipeline.
