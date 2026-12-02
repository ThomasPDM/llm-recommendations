[English version](README.md)

# LLM sur GPU NVIDIA (CUDA, conteneur Debian)

Ce dossier lance le modèle avec l'accélération GPU **CUDA**, dans un conteneur Debian. C'est le backend à utiliser sur une machine Linux avec un GPU NVIDIA, ou sous Windows via **WSL2** + Docker Desktop. Pour la vue d'ensemble des modèles et des réglages partagés, voir `llm/fr-README.md`.

## Dépendances

- Docker en fonctionnement.
- Un GPU NVIDIA et le **NVIDIA Container Toolkit** installé (pour `--gpus`).
- Un pilote NVIDIA assez récent : la version de CUDA choisie avec `-C` fixe le pilote minimal (voir « Versions de CUDA » ci-dessous).
- Sous Windows : **WSL2** (Ubuntu) avec Docker Desktop et le support GPU activé.
- Une connexion internet pour le **premier** lancement (construction de l'image et téléchargement du modèle).

L'image `bonsai-cuda:<version>` contient Debian, le toolkit CUDA et un `llama.cpp` déjà compilé. Le pilote NVIDIA n'est **pas** dans l'image : il est fourni par l'hôte au moment de l'exécution. Le **modèle n'est pas** dans l'image : il est téléchargé une fois dans `llm/cuda/build/models/`, puis réutilisé hors ligne.

## Versions de CUDA

L'option `-C` (obligatoire) choisit la version majeure de CUDA, donc l'image de base, le toolkit et les architectures compilées. Prenez la plus récente que votre pilote accepte :

| `-C` | Toolkit | Pilote minimal | GPU couverts |
| --- | --- | --- | --- |
| `11` | CUDA 11.8 | ≥ 520 | Pascal, Volta, Turing, Ampere, Ada, Hopper |
| `12` | CUDA 12.4 | ≥ 550 | Turing, Ampere, Ada, Hopper |
| `13` | CUDA 13.2 | ≥ 580 | Turing, Ampere, Ada, Hopper, Blackwell |

Les pilotes NVIDIA sont rétrocompatibles : une image ancienne tourne sur un pilote plus récent, donc l'image `11` fonctionne aussi sur les pilotes 12 et 13. L'image `13` est recommandée pour les GPU **Blackwell** (RTX série 50). Chaque version donne une image distincte (`bonsai-cuda:11.8`, `12.4`, `13.2`), construite une fois puis réutilisée.

Le numéro « CUDA Version » affiché par `nvidia-smi` est le CUDA **maximal** supporté par le pilote, pas le toolkit installé : c'est ce numéro qui compte pour choisir `-C`.

Seule la version `13` a été construite et testée jusqu'ici ; les versions `11` et `12` ne sont **pas encore validées** sur du matériel.

## Démarrage

```bash
bash llm/cuda/run.sh -C 13
```

1. Il construit l'image de la version choisie si elle est absente.
2. Il télécharge le modèle dans `build/models/` (via l'image, donc pas besoin de Python sur l'hôte).
3. Il vérifie que le port est libre.
4. Il démarre `llama-server` dans un conteneur détaché et attend que `/health` réponde.

Tout est stocké dans le dossier `llm/cuda/build/` créé à côté de ce script ; les lancements suivants se font donc **hors ligne**.

**Espace disque.** L'image Docker pèse environ **15 Go** pour CUDA 13.2 (moins pour 11.8), auquel s'ajoute le modèle dans `build/models/` : prévoyez **~15 à 23 Go** selon le modèle. Si vous construisez plusieurs versions de CUDA, chacune a sa propre image. La construction peut aussi laisser un **cache de build** d'une vingtaine de Go ; libérez-le avec `docker builder prune`.

## Configuration recommandée selon la mémoire

Le modèle (`-M`), le contexte (`-c`) et le cache KV (`-q`) se choisissent selon la **mémoire du GPU (VRAM)**, car le modèle y est entièrement déchargé (`-ngl 999`). Le tableau part de la **mémoire totale** de la machine ; si vous disposez d'un **GPU dédié**, comparez plutôt la colonne **Mémoire effective** à votre VRAM.

| Mémoire totale | Modèle | Contexte | Cache KV | MTP (optionnel) | Mémoire effective (Go) |
| --- | --- | ---: | --- | --- | --- |
| < 4 Go | 2b | 32768 | q8_0 | non pris en charge | 1,2 |
| ≥ 4 Go | 4b | 32768 | q8_0 | CUDA, Metal | 2,2 + 0,1 (MTP) |
| ≥ 8 Go | 9b | 98304 | q8_0 | CUDA, Metal | 4,6 + 0,3 (MTP) |
| ≥ 12 Go | 9b | 163840 | f16 | CUDA, Metal | 8,3 + 0,3 (MTP) |
| ≥ 16 Go | 27b | 98304 | q8_0 | CUDA, Metal | 11,5 + 0,2 (MTP) |
| ≥ 20 Go | 27b | 98304 | f16 | CUDA, Metal | 14,5 + 0,2 (MTP) |
| ≥ 24 Go | 27b | 163840 | f16 | CUDA, Metal | 18,8 + 0,2 (MTP) |

La colonne **Mémoire effective** est la mémoire réellement utilisée : le premier nombre sans MTP, puis `+ X (MTP)` l'ajout de la tête de brouillon quand le décodage spéculatif est actif. Le MTP n'est recommandé que sur CUDA et Metal (voir `llm/fr-README.md`).

Commandes correspondantes, avec `-C 13` (remplacez par la version adaptée à votre pilote) :

```bash
bash llm/cuda/run.sh -C 13 -M 2b  -c 32768  -q q8
bash llm/cuda/run.sh -C 13 -M 4b  -c 32768  -q q8  -s
bash llm/cuda/run.sh -C 13 -M 9b  -c 98304  -q q8  -s
bash llm/cuda/run.sh -C 13 -M 9b  -c 163840 -q f16 -s
bash llm/cuda/run.sh -C 13 -M 27b -c 98304  -q q8  -s
bash llm/cuda/run.sh -C 13 -M 27b -c 98304  -q f16 -s
bash llm/cuda/run.sh -C 13 -M 27b -c 163840 -q f16 -s
```

Le palier `< 8 Go` n'est pas destiné à un usage agentique. Pour un **simple chat** (sans agent), un contexte de `32768` suffit ; pour un usage **agentique** (OpenHands, tâches longues), gardez un contexte large (`98304` à `163840`). Renseignez la **même** taille de contexte dans l'outil qui se connecte (voir `openwebui/fr-README.md` pour un simple chat, `openhands/fr-README.md` pour un agent).

## Problèmes fréquents

| Symptôme | Cause probable et solution |
| --- | --- |
| `ERROR: -C is required` | La version de CUDA n'a pas été donnée. Relancez avec `-C 11`, `-C 12` ou `-C 13` (voir « Versions de CUDA »). |
| `ERROR: unsupported CUDA major version` | `-C` doit valoir `11`, `12` ou `13`. |
| `CUDA driver version is insufficient for CUDA runtime version` | Le pilote est trop ancien pour la version choisie. Prenez une version plus basse avec `-C`, ou mettez à jour le pilote. |
| `Docker is required` | Docker n'est pas installé. |
| `the Docker daemon is not responding` | Docker n'est pas démarré. Lancez Docker Desktop et attendez qu'il soit prêt. |
| `container bonsai-llm-cuda is already running` | Un serveur tourne déjà. Arrêtez-le avec `docker stop bonsai-llm-cuda`. |
| `port 8123 is already in use` | Un autre processus écoute déjà. Arrêtez-le, ou changez de port avec `-p`. |
| `TIMEOUT after ~180s` | Le serveur n'a pas répondu. Regardez `build/logs/bonsai-llm.out` : le plus souvent un manque de VRAM (réduisez `-M` ou `-c`). |
| `-s needs a model with an MTP draft head` | Le preset choisi n'embarque pas de tête de brouillon (voir `-l`, colonne `MTP` : seul `2b` n'en a pas). Prenez `4b`, `9b` ou `27b`, ou retirez `-s`. |
| Erreur CUDA à la compilation | L'architecture du GPU n'est pas dans l'image. Ajoutez-la à `cuda.<version>.arch` dans `llm/config.yaml` (voir « Reconstruire pour d'autres GPU »). |

## Options

| Option | Description |
| --- | --- |
| `-C CUDA` | Version majeure de CUDA : `11`, `12` ou `13` (**obligatoire**). |
| `-u` | Reconstruit l'image et met à jour le modèle téléchargé. |
| `-p PORT` | Port du serveur HTTP (défini dans `llm/config.yaml`). |
| `-g GPU_DEVICE` | Index du GPU NVIDIA (par défaut : `0`). |
| `-M MODELE` | Choisit un modèle : un preset (voir `-l`) ou `depot:fichier.gguf`. |
| `-m CHEMIN` | Utilise un fichier GGUF personnalisé de l'hôte. |
| `-t THREADS` | Nombre de threads CPU. |
| `-c CONTEXTE` | Taille du contexte (définie dans `llm/config.yaml`). |
| `-q KV` | Type de cache KV : `q8` (défaut) ou `f16`. |
| `-s` | Active le décodage spéculatif MTP (modèle avec tête de brouillon). |
| `-l` | Liste les presets de modèles disponibles. |
| `-h` | Affiche l'aide. |

Les options `-m` et `-M` sont exclusives.

## Informations complémentaires

### Fichiers créés dans `llm/cuda/build/`

| Chemin | Contenu |
| --- | --- |
| `build/models` | Le fichier du modèle `.gguf`. |
| `build/logs/bonsai-llm.out` | Le journal du serveur. |

### Vérifier et arrêter le serveur

```bash
curl http://127.0.0.1:8123/health
docker stop bonsai-llm-cuda      # pour l'arrêter
tail -f llm/cuda/build/logs/bonsai-llm.out
```

### Reconstruire pour d'autres GPU

Chaque version compile `llama.cpp` pour les architectures listées dans `cuda.<version>.arch` de `llm/config.yaml` : `61;70;75;80;86;89;90` pour `11` (Pascal/Volta inclus), `75;80;86;89;90` pour `12`, et `75;80;86;89;90;120` pour `13` (le fork convertit `120` en `120a`, requis pour les tenseurs FP4 de Blackwell). L'image couvre donc la plupart des GPU sans reconstruction. Pour cibler une autre architecture, ajoutez-la dans `llm/config.yaml`, puis relancez avec `-u`.

Pour construire l'image à la main, passez les mêmes arguments qu'`run.sh` :

```bash
docker build \
  --build-arg DEBIAN_RELEASE=13 \
  --build-arg CUDA_MM=13-2 \
  --build-arg CMAKE_CUDA_ARCHITECTURES="75;89" \
  -t bonsai-cuda:13.2 llm/cuda
```

Pour lancer l'agent de codage par-dessus, voir `openhands/run.sh`. Pour une simple interface de chat, voir `openwebui/run.sh`.
