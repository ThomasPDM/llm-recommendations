[English version](README.md)

# LLM sur Mac Apple Silicon (Metal)

Ce dossier lance le modèle nativement sur macOS, avec l'accélération GPU **Metal**. C'est le backend à utiliser sur un Mac Apple Silicon. Pour la vue d'ensemble des modèles et des réglages partagés, voir `llm/fr-README.md`.

## Dépendances

- Un Mac **Apple Silicon** (puce M1 ou plus récente).
- macOS à jour et [Homebrew](https://brew.sh/) installé.
- Une connexion internet pour le **premier** lancement. Ensuite, tout fonctionne hors ligne.

Le script installe automatiquement les outils manquants via Homebrew (`cmake`, `git`, `python3`) et crée un environnement Python pour l'outil Hugging Face.

## Démarrage

```bash
bash llm/metal/run.sh
```

Le script prépare tout automatiquement, puis démarre le serveur du modèle :

1. Il vérifie que vous êtes bien sur un Mac Apple Silicon.
2. Il installe les outils nécessaires via Homebrew (cmake, git, python3).
3. Il crée un environnement Python et installe l'outil en ligne de commande Hugging Face.
4. Il clone le fork `llama.cpp` de PrismML, puis le compile avec le support Metal.
5. Il télécharge le modèle au format GGUF.
6. Il démarre le serveur `llama-server` sur le port 8123.

Tout est stocké dans le dossier `llm/metal/build/` créé à côté de ce script. Comme les fichiers y restent, le prochain lancement ne retélécharge rien et ne recompile rien : il n'a plus besoin d'internet.

**Espace disque.** Le dossier `build/` occupe environ **2 Go** (dépôt et compilation `llama.cpp`, environnement Python), auquel s'ajoute le fichier du modèle (colonne « Espace disque » de `llm/fr-README.md` : de ~0,5 Go pour `2b` à ~7,5 Go pour `27b`). Prévoyez donc **~2,5 à 9,5 Go** selon le modèle.

## Configuration recommandée selon la mémoire

Le modèle (`-M`), le contexte (`-c`) et le cache KV (`-q`) se choisissent selon la **mémoire unifiée** de votre Mac. Choisissez la ligne selon la **mémoire totale** de la machine.

| Mémoire totale | Modèle | Contexte | Cache KV | MTP (optionnel) | Mémoire effective (Go) |
| --- | --- | ---: | --- | --- | --- |
| < 4 Go | 2b | 32768 | q8_0 | non pris en charge | 1,2 |
| ≥ 4 Go | 4b | 32768 | q8_0 | CUDA, Metal | 2,2 + 0,1 (MTP) |
| ≥ 8 Go | 9b | 98304 | q8_0 | CUDA, Metal | 4,6 + 0,3 (MTP) |
| ≥ 12 Go | 9b | 163840 | f16 | CUDA, Metal | 8,3 + 0,3 (MTP) |
| ≥ 16 Go | 27b | 98304 | q8_0 | CUDA, Metal | 11,5 + 0,2 (MTP) |
| ≥ 20 Go | 27b | 98304 | f16 | CUDA, Metal | 14,5 + 0,2 (MTP) |
| ≥ 24 Go | 27b | 163840 | f16 | CUDA, Metal | 18,8 + 0,2 (MTP) |

La colonne **Mémoire effective** est la mémoire réellement utilisée : le premier nombre sans MTP, puis `+ X (MTP)` l'ajout de la tête de brouillon quand le décodage spéculatif est actif. Le MTP est recommandé sur Metal (voir `llm/fr-README.md`).

Commandes correspondantes :

```bash
bash llm/metal/run.sh -M 2b  -c 32768  -q q8
bash llm/metal/run.sh -M 4b  -c 32768  -q q8  -s
bash llm/metal/run.sh -M 9b  -c 98304  -q q8  -s
bash llm/metal/run.sh -M 9b  -c 163840 -q f16 -s
bash llm/metal/run.sh -M 27b -c 98304  -q q8  -s
bash llm/metal/run.sh -M 27b -c 98304  -q f16 -s
bash llm/metal/run.sh -M 27b -c 163840 -q f16 -s
```

Le palier `< 8 Go` n'est pas destiné à un usage agentique. Pour un **simple chat** (sans agent), un contexte de `32768` suffit et libère de la mémoire ; pour un usage **agentique** (OpenHands, tâches longues), gardez un contexte large (`98304` à `163840`). Renseignez la **même** taille de contexte dans l'outil qui se connecte (voir `openwebui/fr-README.md` pour un simple chat, `openhands/fr-README.md` pour un agent).

## Problèmes fréquents

| Symptôme | Cause probable et solution |
| --- | --- |
| `This script requires macOS` ou `Apple Silicon required` | La machine n'est pas un Mac Apple Silicon. Utilisez `llm/cuda` ou `llm/cpu`. |
| `Homebrew is required` | Installez Homebrew depuis [https://brew.sh/](https://brew.sh/). |
| `Missing dependency: X ... run with -u` | Installez l'outil avec `brew install X`, ou relancez avec `-u`. |
| `Port 8123 is already occupied` | Un autre processus écoute déjà. Arrêtez-le, ou changez de port avec `-p`. |
| `llama-server was not built` | La compilation a échoué. Vérifiez les outils Xcode (`xcode-select --install`), puis relancez avec `-u`. |
| `Custom model does not exist` | Le chemin passé à `-m` est faux. |
| Le téléchargement du modèle échoue | Problème réseau ou Hugging Face. Vérifiez la connexion, puis relancez avec `-u`. |
| Trop lent, ou erreur mémoire | Réduisez le modèle (`-M 4b`) ou le contexte (`-c 32768`). |
| `-s needs a model with an MTP draft head` | Le preset choisi n'embarque pas de tête de brouillon (voir `-l`, colonne `MTP` : seul `2b` n'en a pas). Prenez `4b`, `9b` ou `27b`, ou retirez `-s`. |

## Options

| Option | Description |
| --- | --- |
| `-u` | Force la mise à jour du dépôt, du modèle et de l'environnement Python. |
| `-p PORT` | Port du serveur HTTP (défini dans `llm/config.yaml`). |
| `-M MODELE` | Choisit un modèle : un preset (voir `-l`) ou `depot:fichier.gguf`. |
| `-m CHEMIN` | Utilise un fichier GGUF personnalisé au lieu du modèle par défaut. |
| `-t THREADS` | Nombre de threads CPU. |
| `-c CONTEXTE` | Taille du contexte (définie dans `llm/config.yaml`). |
| `-q KV` | Type de cache KV : `q8` (défaut) ou `f16`. |
| `-s` | Active le décodage spéculatif MTP (modèle avec tête de brouillon). |
| `-l` | Liste les presets de modèles disponibles. |
| `-h` | Affiche l'aide. |

Les options `-m` et `-M` sont exclusives.

## Informations complémentaires

### Fichiers créés dans `llm/metal/build/`

| Chemin | Contenu |
| --- | --- |
| `build/llama.cpp` | Le dépôt `llama.cpp` cloné et compilé. |
| `build/models` | Le fichier du modèle `.gguf`. |
| `build/cache` | Le cache de Hugging Face. |
| `build/hf-venv` | L'environnement Python et l'outil Hugging Face. |
| `build/logs/bonsai-llm.out` | Le journal du serveur. |

### Vérifier et arrêter le serveur

```bash
curl http://127.0.0.1:8123/health      # {"status":"ok"} lorsque le serveur est prêt
tail -f llm/metal/build/logs/bonsai-llm.out
```

Le serveur tourne au premier plan : `Ctrl+C` dans son terminal l'arrête.

Pour lancer l'agent de codage par-dessus, voir `openhands/run.sh`. Pour une simple interface de chat, voir `openwebui/run.sh`.
