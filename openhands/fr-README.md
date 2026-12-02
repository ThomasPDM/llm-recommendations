[English version](README.md)

# OpenHands Agent Canvas

Ce dossier lance [OpenHands](https://github.com/All-Hands-AI/OpenHands), un agent **autonome** : vous lui confiez une **tâche entière** et il l'exécute seul, jusqu'au bout, sans que vous ayez à le piloter. Il tourne dans un conteneur Docker et se branche sur le serveur du modèle local exposé par l'un des backends de `llm/`.

Pour coder vous-même, assisté au fil de vos instructions, préférez `opencode/`.

Le script fonctionne sur **macOS** et sous **Linux** (dont **WSL2**). Il ne modifie rien en dehors de votre dossier personnel : pas de `sudo`, pas de `chmod`, rien n'est écrit ailleurs que dans `$HOME`.

## Prérequis

- Docker installé et démarré.
- Un backend LLM en cours d'exécution sur le port 8123 (voir `llm/metal`, `llm/cuda` ou `llm/cpu`).

## Démarrage


```bash
bash openhands/run.sh
```

Ouvrez ensuite votre navigateur sur [http://127.0.0.1:8871/canvas](http://127.0.0.1:8871/canvas).

## Premier lancement : la fenêtre « add a backend »

À la première ouverture de [http://127.0.0.1:8871/canvas](http://127.0.0.1:8871/canvas), OpenHands affiche une fenêtre **« add a backend »**. Elle ne sert pas à déclarer un fournisseur de modèle, mais à enregistrer l'instance locale d'OpenHands lancée par `openhands/run.sh`. Vous devez la remplir avant de pouvoir utiliser l'agent.

| Champ | Valeur à saisir |
| --- | --- |
| Host name | un nom libre de votre choix, par exemple `local` |
| API key | `some-long-random-secret-that-is-the-api-key` |

La clé API doit être **exactement** la valeur exportée par le script (`LOCAL_BACKEND_API_KEY`). Si vous la modifiez dans `openhands/run.sh`, saisissez la même valeur ici.

Cette étape n'est à faire qu'une seule fois.

## Configurer OpenHands

Après avoir ouvert [http://127.0.0.1:8871/canvas](http://127.0.0.1:8871/canvas), configurez le modèle dans les réglages d'OpenHands. Ces étapes sont à faire une seule fois.

Réglages du LLM :

1. Modèle (model) : `openai/coding-llm`.
2. URL de base (base URL) : `http://host.docker.internal:8123/v1`.
3. Clé API (API key) : n'importe quelle chaîne non vide, par exemple `local`.
4. Taille du contexte : `98304` (défaut du backend, ou la valeur passée en `-c`).
5. Mode raisonnement (thinking) : **laissez-le activé, à son budget maximal**. Le modèle raisonne par défaut à l'effort maximal (`xhigh`) ; ne le désactivez pas et ne réduisez pas le budget, c'est ce qui donne les meilleures réponses. Le raisonnement consomme des tokens et du temps : comptez des réponses plus lentes mais plus fiables.
6. « Reasoning Summary » : `Concise`.
7. Streaming : activé.
8. Si le LLM est assez lent, peut-être augmenter le "timeout", par défaut le temps d'attente d'une réponse d'un LLM est de 300s, si le nombre de tokens par seconde inféré est trop faible, la tâche s'arrêtera avec un erreur.

Réglages de l'agent :

1. Activez « Memory Condensation ».
2. Renseignez « Max Size » à **75 %** de la fenêtre de contexte, soit `73728` pour un contexte de `98304` (ou `122880` pour `163840`).

## Récupérer les fichiers produits par l'agent

L'agent écrit dans un dossier **partagé** entre le conteneur et votre machine :

| Côté | Chemin |
| --- | --- |
| Votre machine | `~/projects` (modifiable avec `OPENHANDS_PROJECTS`) |
| Conteneur | `/projects` |

Chaque conversation dispose de son **propre sous-dossier, nommé par l'identifiant de la conversation**. Cet identifiant apparaît dans l'interface d'OpenHands (liste des conversations et barre d'adresse). Les fichiers produits par l'agent se retrouvent donc directement sur votre machine :

```text
~/projects/<identifiant-de-la-conversation>/
```

Rien n'est enfermé dans le conteneur : ouvrez simplement ce dossier sur votre machine pour récupérer les fichiers.

## Taille du contexte

Pour un usage **agentique** (tâches longues, modifications sur plusieurs fichiers), une fenêtre de contexte large est recommandée : **de 98304 à 163840 tokens**, le défaut du backend étant `98304`. Lancez le backend avec la valeur choisie, par exemple :

```bash
bash llm/cuda/run.sh -C 13 -c 163840    # ou -c 98304
```

Renseignez ensuite la **même** valeur au point 4 ci-dessus, et « Max Size » à 75 % de cette valeur (`122880` pour `163840`, `73728` pour `98304`). Ce choix vient de notre propre expérience d'usage et reste **subjectif** : `98304` est un minimum confortable pour un agent, `163840` suffit, et au-delà le gain n'est pas garanti. Un contexte plus large coûte peu de mémoire ici, grâce au cache d'attention quantifié ; le détail est dans `llm/fr-README.md`.

## Problèmes fréquents

**Le port est déjà occupé**
Le script s'arrête si le port 8871 est déjà utilisé. Choisissez un autre port avec `OPENHANDS_PORT`.

**« the Docker daemon is not responding »**
Docker n'est pas démarré. Lancez Docker Desktop, attendez qu'il soit prêt, puis relancez le script.

**Le conteneur ne joint pas le modèle**
Vérifiez que le backend LLM tourne toujours, et que l'URL de base utilise bien `host.docker.internal` (et non `127.0.0.1`) dans les réglages d'OpenHands.

**Problème de partage de fichiers sur macOS**
Docker Desktop ne partage par défaut que les dossiers sous `/Users` et `/Volumes`. Gardez `~/openhands-home` et `~/projects` dans ces emplacements, ou ajoutez votre dossier dans Docker Desktop > Settings > Resources > File sharing.

## Ce que fait le script

1. Il vérifie que le démon Docker répond.
2. Il prépare deux dossiers sur votre machine : `~/openhands-home` (le dossier personnel vu par le conteneur) et `~/projects` (vos projets de code).
3. Il vérifie que le conteneur peut bien écrire dans ces dossiers.
4. Il vérifie que le conteneur peut joindre le serveur du modèle.
5. Il démarre le conteneur OpenHands.

## Variables d'environnement

Vous pouvez modifier le comportement du script en définissant ces variables avant de lancer la commande (par exemple `OPENHANDS_PORT=9000 bash openhands/run.sh`).

| Variable | Valeur par défaut | Description |
| --- | --- | --- |
| `OPENHANDS_IMAGE` | `ghcr.io/openhands/agent-canvas:latest` | Image Docker d'OpenHands. |
| `OPENHANDS_PORT` | `8871` | Port sur lequel OpenHands est exposé. |
| `OPENHANDS_BIND` | `127.0.0.1` | Adresse d'écoute (localhost par défaut). |
| `OPENHANDS_PROJECTS` | `$HOME/projects` | Dossier de vos projets, monté dans le conteneur. |
| `OPENHANDS_HOME` | `$HOME/openhands-home` | Dossier personnel du conteneur. |
| `LLM_PORT` | `8123` | Port du serveur du modèle sur votre machine. |
| `SKIP_LLM_CHECK` | `0` | Mettez `1` pour ignorer la vérification de connexion au modèle (si vous utilisez un modèle distant). |

## À propos de `host.docker.internal`

Depuis un conteneur Docker, l'adresse `127.0.0.1` désigne le conteneur lui-même, pas votre machine. Pour joindre un service qui tourne sur votre machine, on utilise le nom spécial `host.docker.internal`. Sous Docker Desktop (macOS et Windows), ce nom est automatiquement relié au `localhost` de votre machine. Sous Linux, le script ajoute la correspondance via `--add-host`.
