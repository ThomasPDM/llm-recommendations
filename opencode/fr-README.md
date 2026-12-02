[English version](README.md)

# OpenCode

Ce dossier documente l'usage d'[OpenCode](https://opencode.ai), un agent de codage **interactif** : vous codez vous-même et l'agent vous assiste au fil de vos instructions. Il se branche sur le serveur du modèle local exposé par l'un des backends de `llm/`.

À l'inverse, `openhands/` sert à confier une **tâche entière** à un agent autonome qui l'exécute seul, sans que vous ayez à le piloter.

Nous recommandons la **version terminal** (TUI) : elle reste dans votre shell, au plus près de votre code, sans navigateur ni conteneur à gérer. Installation et documentation : [https://opencode.ai/docs/](https://opencode.ai/docs/).

## Se connecter au serveur local

Le dossier [`config/`](config/) contient une configuration OpenCode prête à l'emploi : elle branche OpenCode sur le serveur local, expose le modèle `coding-llm` et en fait le **seul** modèle utilisé. Copiez-la dans votre configuration globale :

```bash
cp -r opencode/config/. ~/.config/opencode/
```

## Configuration recommandée

| Fichier | Rôle |
| --- | --- |
| `config/opencode.json` | Branche OpenCode sur le serveur local (`coding-llm`) et le rend seul fournisseur disponible. Fixe aussi les règles de permissions. |
| `config/AGENTS.md` | Instructions générales données à l'agent : git, tests, style, exécution. |
| `config/rules/<langage>.md` | Règles spécifiques à un langage (`python`, `javascript`, `rust`, `cpp`), chargées uniquement lorsque le dépôt contient ce langage. |

Quelques points pour personnaliser :

- Le serveur doit tourner sur le port `8123` (voir [`llm/fr-README.md`](../llm/fr-README.md)). Si vous changez le port, l'alias (`coding-llm`) ou le contexte (`98304`), mettez à jour `settings.baseURL` et `models.coding-llm.limit.context` dans `config/opencode.json` en conséquence (valeurs de référence dans `llm/config.yaml`).
- Les deux entrées `policies` retirent tous les autres fournisseurs. Supprimez-les pour pouvoir de nouveau choisir un modèle distant dans `/models`.
- Pour ajouter un autre langage, créez `config/rules/<langage>.md` et référencez-le depuis `config/AGENTS.md`, comme pour `rules/python.md`.

La configuration se recharge après chaque enregistrement, sans redémarrer OpenCode.

## Mode raisonnement (thinking)

Le modèle local est un modèle de **raisonnement** : il réfléchit avant de répondre. Notre recommandation est de **toujours le laisser en mode raisonnement, à son budget maximal** — c'est ce qui donne les meilleures réponses, en particulier sur le code et les tâches à plusieurs étapes.

La configuration fournie force déjà ce comportement pour le modèle `coding-llm` (champ `body.chat_template_kwargs` de `config/opencode.json`) :

- `enable_thinking: true` : le raisonnement reste activé ;
- `reasoning_effort: "xhigh"` : effort maximal (le modèle accepte aussi `medium`, plus court).

Le raisonnement consomme des tokens et du temps : comptez des réponses plus lentes mais plus fiables. Le raisonnement est renvoyé dans le champ `reasoning_content`, qu'OpenCode affiche séparément de la réponse. Pour une question simple où vous préférez la vitesse, vous pouvez retirer ce champ `body` du modèle.
