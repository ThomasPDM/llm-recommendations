[English version](README.md)

# LLM

Ce dossier contient le serveur du modèle de langage, avec un backend par type de machine. Chaque backend est un script qui prépare tout (compilation, modèle) puis expose une API compatible OpenAI.

## Les modèles PrismML « Ternary Bonsai »

Les scripts sont faits pour les modèles publiés par PrismML sur [https://huggingface.co/prism-ml](https://huggingface.co/prism-ml). Ils sont intéressants pour l'inférence locale parce qu'ils sont **fortement quantifiés** : les poids sont *ternaires* (`{-1, 0, +1}` avec une échelle FP16 par groupe), soit environ **1.8 à 2.2 bits par poids** au lieu de 16. Un modèle 27B tient ainsi dans moins de 8 Go, et un 9B dans moins de 3 Go.


## Connexion

Le serveur expose une API compatible avec celle d'OpenAI, tout outil capable de s'y connecter peut donc l'utiliser sur le port `8123` :

| Paramètre | Valeur |
| --- | --- |
| URL de base | `http://127.0.0.1:8123/v1` (depuis votre machine) |
| URL de base | `http://host.docker.internal:8123/v1` (depuis un conteneur Docker) |
| Nom du modèle | `coding-llm` (alias configurable) |
| Clé API | N'importe quelle chaîne non vide |

Le serveur expose une API compatible avec celle d'OpenAI : tout outil capable de s'y connecter peut donc l'utiliser. Renseignez la **même** taille de contexte que le backend, et une clé API quelconque non vide.



## Choisir votre backend

Chaque backend a son propre `fr-README.md`, avec ses dépendances, la configuration recommandée selon la mémoire, ses problèmes fréquents et ses options.

| Dossier | Backend | À utiliser sur |
| --- | --- | --- |
| [`llm/metal`](metal/fr-README.md) | Apple Silicon (Metal) | Un Mac Apple Silicon. |
| [`llm/cuda`](cuda/fr-README.md) | CUDA (conteneur Debian, selon la version CUDA) | Une machine Linux avec GPU NVIDIA, ou Windows via WSL2. |
| [`llm/cpu`](cpu/fr-README.md) | CPU (conteneur Debian 13) | Une machine sans GPU, ou Windows via WSL2. |

Chaque backend recommande un modèle et un contexte selon la mémoire de votre machine : voyez la section « Configuration recommandée selon la mémoire » de son `fr-README.md`.

## Choisir un modèle et un contexte

Le modèle (`-M`), la taille du contexte (`-c`) et le type de cache d'attention (`-q`) se choisissent ensemble. Ces modèles sont à **attention hybride** (3 couches linéaires pour 1 couche pleine) : seul un quart des couches utilise un cache K/V, donc il reste petit même à grand contexte.

Le catalogue des modèles :

| Preset | Modèle | Espace disque | Vitesse | Qualité |
| --- | --- | ---: | --- | --- |
| `2b` | Ternary Bonsai 2 2B | 0,52 Go | très rapide | passable |
| `4b` | Ternary Bonsai 2 4B | 1,27 Go | rapide | correcte|
| `9b` | Ternary Bonsai 2 9B | 2,68 Go | moyen | plutôt bonne |
| `27b` | Ternary Bonsai 2.5 27B | 7,49 Go | le plus lent | bonne |

L'espace disque correspond au fichier MTP (voir la section « Décodage spéculatif (MTP) »), que les scripts utilisent toujours : les poids du modèle plus une petite tête de brouillon.

### Configuration recommandée selon la mémoire

Choisissez la ligne selon la **mémoire totale** de votre machine (mémoire unifiée sur Mac, RAM sur CPU). Si vous disposez d'un **GPU dédié**, comparez plutôt la colonne **Mémoire effective** à votre VRAM.

| Mémoire totale | Modèle | Contexte | Cache KV | MTP (optionnel) | Mémoire effective (Go) |
| --- | --- | ---: | --- | --- | --- |
| < 4 Go | 2b | 32768 | q8_0 | non pris en charge | 1,2 |
| ≥ 4 Go | 4b | 32768 | q8_0 | CUDA, Metal | 2,2 + 0,1 (MTP) |
| ≥ 8 Go | 9b | 98304 | q8_0 | CUDA, Metal | 4,6 + 0,3 (MTP) |
| ≥ 12 Go | 9b | 163840 | f16 | CUDA, Metal | 8,3 + 0,3 (MTP) |
| ≥ 16 Go | 27b | 98304 | q8_0 | CUDA, Metal | 11,5 + 0,2 (MTP) |
| ≥ 20 Go | 27b | 98304 | f16 | CUDA, Metal | 14,5 + 0,2 (MTP) |
| ≥ 24 Go | 27b | 163840 | f16 | CUDA, Metal | 18,8 + 0,2 (MTP) |

La colonne **Mémoire effective** est la mémoire réellement utilisée : le premier nombre sans MTP, puis `+ X (MTP)` l'ajout de la tête de brouillon quand le décodage spéculatif est actif. `9b` au contexte `98304` avec un cache `q8_0` est la configuration par défaut. La vitesse et la qualité sont indicatives : seul le `27b` dispose de chiffres publiés par PrismML.

Le **cache KV** (`-q`) vaut `q8_0` par défaut (quasi sans perte, moitié de la mémoire du `f16`) ou `f16` (qualité de référence, deux fois plus de mémoire). `q4_0` n'est pas proposé : PrismML le classe comme expérimental et il dégrade la qualité.

### Usage agentique : privilégier un grand contexte

Pour un agent de codage (OpenHands, tâches longues), une fenêtre large est recommandée : **de 98304 à 163840 tokens**. Le `27b` est à privilégier si la mémoire le permet. Exemple :

```bash
bash llm/metal/run.sh -M 27b -c 98304 -q q8 -s    # ou -c 163840 -q f16
```

Ce choix vient de l'expérience d'usage et reste **subjectif** :  `98304` comme un minimum confortable pour l'utilisation d'agents, et `163840` comme suffisant ; au-delà, le gain semble négligeable. Renseignez la **même** taille de contexte dans l'outil qui se connecte au serveur.

## Décodage spéculatif (MTP)

Les modèles `4b`, `9b` et `27b` existent en variante **MTP** : le fichier contient, en plus du modèle, une petite tête de brouillon qui devine les prochains tokens. Le modèle principal vérifie ensuite ces tokens en une seule passe et ne garde que ceux qu'il aurait produits lui-même : la sortie est donc équivalente, seule la vitesse change. Le gain est d'environ **1,5 à 1,8×** en génération sur CUDA, et d'environ **1,1×** sur Metal.

Le décodage spéculatif est **désactivé par défaut** ; activez-le avec `-s`. Il n'est disponible que sur un modèle qui embarque la tête (voir `-l`, colonne `MTP`) et n'est **pas recommandé sur CPU** (non mesuré) : il est donc recommandé sur CUDA et Metal, où il est disponible.

```bash
bash llm/cuda/run.sh -C 13 -M 9b -c 98304 -q q8 -s
```

À savoir : la tête relit le prompt, donc le *prefill* (traitement du prompt) est un peu plus lent avec MTP (10 à 25 % sur CUDA). Pour les prompts longs suivis de réponses courtes, MTP peut donc ralentir l'ensemble ; dans ce cas, laissez `-s` de côté.

## Configuration commune

Les valeurs partagées par les trois backends vivent dans `llm/config.yaml` : le modèle par défaut, le catalogue de modèles, le port, le contexte, le type de cache KV (`q8_0` ou `f16`) et les réglages du décodage spéculatif MTP. Modifier ce fichier change le comportement de tous les backends à la fois.

Pour essayer un autre modèle sans éditer la config :

```bash
bash llm/cuda/run.sh -l          # liste les presets (colonne MTP incluse)
bash llm/cuda/run.sh -C 13 -M 27b      # utilise un preset
bash llm/cuda/run.sh -C 13 -M prism-ml/Ternary-Bonsai-2-4B-gguf:Ternary-Bonsai-2-4B-PQ2_0-MTP-Q8_0.gguf
```

Pour ajouter un modèle de façon durable, ajoutez une entrée sous `models:` dans `llm/config.yaml` avec le dépôt Hugging Face, le nom du fichier `.gguf` et, si le fichier embarque une tête de brouillon, `mtp: true`.

### Mise en veille automatique

Par défaut, le serveur se met en veille après `sleep_idle_seconds` secondes sans requête (600 s, soit 10 minutes). La veille **décharge le modèle** et libère la mémoire, GPU incluse ; la requête suivante le recharge automatiquement, ce qui ajoute quelques secondes de délai.

Réglez `server.sleep_idle_seconds` dans `llm/config.yaml` :

- `-1` : désactive la veille (le modèle reste chargé en permanence) ;
- `600` : valeur par défaut ;
- toute autre valeur : délai d'inactivité en secondes avant la mise en veille.
