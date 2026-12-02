[English version](README.md)

# LLM sur CPU (conteneur Debian)

Ce dossier lance le modèle sur le **CPU uniquement**, dans un conteneur Debian 13. C'est le backend à utiliser quand aucun GPU n'est disponible (machine Linux sans GPU NVIDIA, Windows via **WSL2** + Docker Desktop, etc.). Pour la vue d'ensemble des modèles et des réglages partagés, voir `llm/fr-README.md`.

## Dépendances

- Docker en fonctionnement.
- Une connexion internet pour le **premier** lancement.

L'image `bonsai-cpu:13` contient Debian 13 et un `llama.cpp` compilé pour le CPU (avec OpenBLAS) ; aucun GPU n'est requis. Le **modèle n'est pas** dans l'image : il est téléchargé une fois dans `llm/cpu/build/models/`, puis réutilisé hors ligne.

## Démarrage

```bash
bash llm/cpu/run.sh
```

1. Il construit l'image si elle est absente.
2. Il télécharge le modèle dans `build/models/` (via l'image, donc pas besoin de Python sur l'hôte).
3. Il vérifie que le port est libre.
4. Il démarre `llama-server` dans un conteneur détaché et attend que `/health` réponde.

Tout est stocké dans le dossier `llm/cpu/build/` créé à côté de ce script ; les lancements suivants se font donc **hors ligne**.

**Espace disque.** L'image Docker pèse environ **3 Go**, auquel s'ajoute le modèle dans `build/models/` : prévoyez **~3,5 à 10,5 Go** selon le modèle.

## Configuration recommandée selon la mémoire

Le modèle (`-M`), le contexte (`-c`) et le cache KV (`-q`) se choisissent selon la **mémoire vive (RAM)**. Sur CPU, un grand modèle est nettement plus lent : privilégiez `2b` ou `4b`, et ne prenez `9b` ou `27b` que si vous acceptez la lenteur. Choisissez la ligne selon la **mémoire totale** de la machine.

| Mémoire totale | Modèle | Contexte | Cache KV | MTP (optionnel) | Mémoire effective (Go) |
| --- | --- | ---: | --- | --- | --- |
| < 4 Go | 2b | 32768 | q8_0 | non pris en charge | 1,2 |
| ≥ 4 Go | 4b | 32768 | q8_0 | CUDA, Metal | 2,2 + 0,1 (MTP) |
| ≥ 8 Go | 9b | 98304 | q8_0 | CUDA, Metal | 4,6 + 0,3 (MTP) |
| ≥ 12 Go | 9b | 163840 | f16 | CUDA, Metal | 8,3 + 0,3 (MTP) |
| ≥ 16 Go | 27b | 98304 | q8_0 | CUDA, Metal | 11,5 + 0,2 (MTP) |
| ≥ 20 Go | 27b | 98304 | f16 | CUDA, Metal | 14,5 + 0,2 (MTP) |
| ≥ 24 Go | 27b | 163840 | f16 | CUDA, Metal | 18,8 + 0,2 (MTP) |

La colonne **Mémoire effective** est la mémoire réellement utilisée : le premier nombre sans MTP, puis `+ X (MTP)` l'ajout de la tête de brouillon quand le décodage spéculatif est actif. La colonne **MTP** n'indique que les appareils où il est recommandé ; sur CPU il ne l'est pas (non mesuré), donc les commandes ci-dessous ne l'activent pas.

Commandes correspondantes :

```bash
bash llm/cpu/run.sh -M 2b  -c 32768  -q q8
bash llm/cpu/run.sh -M 4b  -c 32768  -q q8
bash llm/cpu/run.sh -M 9b  -c 98304  -q q8
bash llm/cpu/run.sh -M 9b  -c 163840 -q f16
bash llm/cpu/run.sh -M 27b -c 98304  -q q8
bash llm/cpu/run.sh -M 27b -c 98304  -q f16
bash llm/cpu/run.sh -M 27b -c 163840 -q f16
```

Le palier `< 8 Go` n'est pas destiné à un usage agentique. Sur CPU, ne prenez pas forcément le plus grand modèle qui tient dans la mémoire : l'inférence devient nettement plus lente à mesure que le modèle grandit. Pour un **simple chat**, `32768` suffit, accélère nettement les réponses, et le modèle `4b` offre déjà un bon équilibre vitesse/qualité. Ce n'est qu'un point de départ : essayez les différents modèles et gardez celui qui vous convient le mieux, en arbitrant entre vitesse d'inférence et qualité. Le contexte a un coût de calcul important sur CPU, alors renseignez la **même** taille de contexte dans l'outil qui se connecte (voir `openwebui/fr-README.md` pour un simple chat, `openhands/fr-README.md` pour un agent).

## Problèmes fréquents

| Symptôme | Cause probable et solution |
| --- | --- |
| `Docker is required` | Docker n'est pas installé. |
| `the Docker daemon is not responding` | Docker n'est pas démarré. Lancez Docker Desktop et attendez qu'il soit prêt. |
| `container bonsai-llm-cpu is already running` | Un serveur tourne déjà. Arrêtez-le avec `docker stop bonsai-llm-cpu`. |
| `port 8123 is already in use` | Un autre processus écoute déjà. Arrêtez-le, ou changez de port avec `-p`. |
| `TIMEOUT after ~180s` | Le serveur n'a pas répondu. Regardez `build/logs/bonsai-llm.out` : le chargement du modèle peut être long sur CPU. |
| Réponses très lentes | Réduisez le contexte (`-c 32768`) ou le modèle (`-M 4b`), et ajustez les threads avec `-t`. |
| `-s needs a model with an MTP draft head` | Le preset choisi n'embarque pas de tête de brouillon (voir `-l`, colonne `MTP` : seul `2b` n'en a pas). Prenez `4b`, `9b` ou `27b`, ou retirez `-s`. |

## Options

| Option | Description |
| --- | --- |
| `-u` | Reconstruit l'image et met à jour le modèle téléchargé. |
| `-p PORT` | Port du serveur HTTP (défini dans `llm/config.yaml`). |
| `-M MODELE` | Choisit un modèle : un preset (voir `-l`) ou `depot:fichier.gguf`. |
| `-m CHEMIN` | Utilise un fichier GGUF personnalisé de l'hôte. |
| `-t THREADS` | Nombre de threads CPU (par défaut : laissé à `llama.cpp`). |
| `-c CONTEXTE` | Taille du contexte (définie dans `llm/config.yaml`). |
| `-q KV` | Type de cache KV : `q8` (défaut) ou `f16`. |
| `-s` | Active le décodage spéculatif MTP (modèle avec tête de brouillon). |
| `-l` | Liste les presets de modèles disponibles. |
| `-h` | Affiche l'aide. |

Les options `-m` et `-M` sont exclusives.

## Informations complémentaires

### Fichiers créés dans `llm/cpu/build/`

| Chemin | Contenu |
| --- | --- |
| `build/models` | Le fichier du modèle `.gguf`. |
| `build/logs/bonsai-llm.out` | Le journal du serveur. |

### Vérifier et arrêter le serveur

```bash
curl http://127.0.0.1:8123/health
docker stop bonsai-llm-cpu      # pour l'arrêter
tail -f llm/cpu/build/logs/bonsai-llm.out
```

Pour lancer l'agent de codage par-dessus, voir `openhands/run.sh`. Pour une simple interface de chat, voir `openwebui/run.sh`.
