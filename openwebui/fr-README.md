[English version](README.md)

# Open WebUI

Ce dossier lance [Open WebUI](https://github.com/open-webui/open-webui), une **interface de chat auto-hébergée** dans votre navigateur : un simple frontal (UI) qui se branche sur n'importe quelle **API compatible OpenAI** — le serveur local de `llm/`, mais aussi OpenRouter, Ollama, LiteLLM, etc. Elle tourne dans un conteneur Docker.

À la différence de `opencode/` (coder soi-même, assisté au fil des instructions) et de `openhands/` (confier une tâche entière à un agent autonome), Open WebUI ne fait **pas** de codage ni d'accès aux fichiers : c'est une interface de discussion, générale et légère.

Le script utilise l'image `:slim` (environ 197 Mo, environ 300 Mio au repos) et il ne faut **rien de plus** pour une conversation simple : pas de base de données externe, pas de service supplémentaire.

Le script fonctionne sur **macOS** et sous **Linux** (dont **WSL2**). Il ne modifie rien en dehors de Docker : pas de `sudo`, pas de `chmod`, rien n'est écrit dans votre dossier personnel.

## Prérequis

- Docker installé et démarré.
- Une API compatible OpenAI à portée : le serveur local sur le port 8123 (voir `llm/metal`, `llm/cuda` ou `llm/cpu`), ou une API distante (OpenRouter, Ollama, LiteLLM…).

## Démarrage


```bash
bash openwebui/run.sh
```

Ouvrez ensuite votre navigateur sur [http://127.0.0.1:8872](http://127.0.0.1:8872).

## Premier lancement : créer un compte

Au premier démarrage, Open WebUI ne connaît aucun utilisateur : le **premier compte créé devient administrateur**. C'est un compte **local** au conteneur, sans lien avec un service en ligne, et il n'y a pas de mot de passe imposé. Cette étape n'est à faire qu'une seule fois : les comptes sont conservés dans le volume Docker (voir « Vos données (volume Docker) »).

Comme l'écoute est limitée à `127.0.0.1` par défaut, l'interface n'est joignable que depuis votre machine.

## Pointer vers une API compatible OpenAI

Le script branche déjà l'interface sur le serveur local (`http://host.docker.internal:8123/v1`). Pour utiliser une autre API, surchargez l'URL de base et la clé au lancement :

| API | URL de base (`OPENAI_API_BASE_URL`) | Clé (`OPENAI_API_KEY`) |
| --- | --- | --- |
| Serveur local (`llm/`) | `http://host.docker.internal:8123/v1` (défaut) | n'importe quelle chaîne, par exemple `local` |
| OpenRouter | `https://openrouter.ai/api/v1` | votre clé OpenRouter |
| Ollama | `http://host.docker.internal:11434/v1` | n'importe quelle chaîne, par exemple `ollama` |
| LiteLLM | `http://host.docker.internal:4000/v1` | la clé configurée dans LiteLLM |

Exemple avec OpenRouter :

```bash
OPENAI_API_BASE_URL=https://openrouter.ai/api/v1 \
OPENAI_API_KEY=sk-or-... \
SKIP_LLM_CHECK=1 \
bash openwebui/run.sh
```

Le `SKIP_LLM_CHECK=1` évite la vérification de connexion au serveur local, inutile pour une API distante.

Ces variables ne s'appliquent qu'**au premier démarrage** : une fois l'instance initialisée, Open WebUI conserve ses réglages dans son volume et ignore les variables. Pour changer d'API sans perdre l'historique, modifiez-la dans les réglages de l'interface ; pour repartir des variables, supprimez le volume (voir « Vos données (volume Docker) »).

## Ce que l'image `:slim` ne fait pas

L'image `:slim` n'embarque volontairement **pas** de modèle d'embedding. Conséquence directe :

- La **conversation simple** fonctionne sans rien de plus.
- La **recherche web**, la **RAG** (documents, base de connaissances) et l'**analyse de documents** ne fonctionnent pas telles quelles : elles demandent un moteur d'embedding, local ou via une API.

C'est exactement le périmètre visé ici : une interface de chat légère. Si vous voulez ces fonctions, ajoutez un moteur d'embedding dans l'interface, ce qui dépasse ce dossier.

## Taille du contexte

Une conversation ne nécessite pas une fenêtre aussi large qu'un agent : **`32768` suffit** dans la plupart des cas et accélère les réponses. Lancez donc le serveur avec `-c 32768` (ou la valeur par défaut du backend) pour du chat pur. Rien à régler côté Open WebUI : le modèle annonce sa fenêtre lui-même.

## Vos données (volume Docker)

L'instance conserve **tout** dans un volume Docker nommé `open-webui`, monté sur `/app/backend/data` :

- la base SQLite `webui.db` : comptes et historiques de conversation ;
- les réglages de l'instance (c'est aussi ce qui explique le comportement décrit plus haut) ;
- les fichiers téléversés.

Le script démarre le conteneur avec `--rm` : **arrêter le conteneur n'efface rien**. Le volume survit tant que vous ne le supprimez pas vous-même.

| Besoin | Commande |
| --- | --- |
| Voir où vit le volume | `docker volume inspect open-webui` (champ `Mountpoint`) |
| Lister le contenu | `docker run --rm -v open-webui:/data alpine ls -la /data` |
| Sauvegarder | `docker run --rm -v open-webui:/data -v "$PWD":/backup alpine tar -C /data -czf /backup/openwebui-backup.tgz .` |
| Restaurer | `docker run --rm -v open-webui:/data -v "$PWD":/backup alpine tar -C /data -xzf /backup/openwebui-backup.tgz` |
| Supprimer (repartir de zéro) | `docker stop openwebui-$(whoami)`, puis `docker volume rm open-webui` |

Sous macOS, le champ `Mountpoint` de `docker volume inspect` pointe à l'intérieur de la machine virtuelle de Docker et n'est pas explorable directement : passez par les commandes `alpine` ci-dessus pour lire, sauvegarder ou restaurer les fichiers.

Si vous avez choisi un autre nom de volume avec `OPENWEBUI_DATA`, remplacez `open-webui` par ce nom dans toutes les commandes.

Supprimer le volume efface donc les comptes et tout l'historique : le prochain démarrage repart d'une instance vierge, avec un nouveau premier compte administrateur.

## Problèmes fréquents

**Le port est déjà occupé**
Le script s'arrête si le port 8872 est déjà utilisé. Choisissez un autre port avec `OPENWEBUI_PORT`.

**« the Docker daemon is not responding »**
Docker n'est pas démarré. Lancez Docker Desktop, attendez qu'il soit prêt, puis relancez le script.

**Le conteneur ne joint pas l'API**
Vérifiez que le serveur local tourne toujours, et que l'URL de base utilise bien `host.docker.internal` (et non `127.0.0.1`). Pour une API distante, passez `SKIP_LLM_CHECK=1`.

**Mes variables d'environnement ne changent rien**
Une fois l'instance initialisée, Open WebUI lit ses réglages dans son volume et ignore les variables. Modifiez l'API dans les réglages de l'interface pour garder l'historique, ou supprimez le volume pour repartir des variables (voir « Vos données (volume Docker) »).

## Ce que fait le script

1. Il vérifie que le démon Docker répond.
2. Il vérifie que le conteneur peut joindre l'API compatible OpenAI.
3. Il démarre le conteneur Open WebUI, en montant le volume `open-webui` pour les données.

## Variables d'environnement

Vous pouvez modifier le comportement du script en définissant ces variables avant de lancer la commande (par exemple `OPENWEBUI_PORT=9000 bash openwebui/run.sh`).

| Variable | Valeur par défaut | Description |
| --- | --- | --- |
| `OPENWEBUI_IMAGE` | `ghcr.io/open-webui/open-webui:slim` | Image Docker d'Open WebUI. |
| `OPENWEBUI_PORT` | `8872` | Port sur lequel l'interface est exposée. |
| `OPENWEBUI_BIND` | `127.0.0.1` | Adresse d'écoute (localhost par défaut). |
| `OPENWEBUI_DATA` | `open-webui` | Nom du volume Docker (ou chemin) pour les données. |
| `OPENAI_API_BASE_URL` | `http://host.docker.internal:8123/v1` | URL de base de l'API compatible OpenAI. |
| `OPENAI_API_KEY` | `local` | Clé API envoyée à cette API. |
| `LLM_PORT` | `8123` | Port du serveur du modèle, utilisé pour construire l'URL par défaut. |
| `SKIP_LLM_CHECK` | `0` | Mettez `1` pour ignorer la vérification de connexion à l'API (API distante). |

## À propos de `host.docker.internal`

Depuis un conteneur Docker, l'adresse `127.0.0.1` désigne le conteneur lui-même, pas votre machine. Pour joindre un service qui tourne sur votre machine (le serveur du modèle, Ollama, LiteLLM…), on utilise le nom spécial `host.docker.internal`. Sous Docker Desktop (macOS et Windows), ce nom est automatiquement relié au `localhost` de votre machine. Sous Linux, le script ajoute la correspondance via `--add-host`.
