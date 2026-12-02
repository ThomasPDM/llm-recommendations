[English version](README.md)

# LLM local

Ce dépôt explique comment utiliser un grand modèle de langage (LLM) **localement**, sans dépendre d'un service en ligne, puis comment y brancher des outils, notamment des agents pour programmer et une interface de chat. Le serveur expose une API compatible avec celle d'OpenAI : tout outil compatible peut s'y connecter.

## Pourquoi un LLM local ?

- **Confidentialité** : vos prompts et votre code ne quittent pas votre machine.
- **Sans coût d'API** : aucune requête facturée, aucun quota à surveiller.
- **Autonome** : fonctionne hors ligne, sans compte ni clé d'API distante.
- **Contrôle** : vous choisissez le modèle, la taille du contexte et le matériel.

## Contenu du dépôt

| Dossier | Rôle | Détails |
| --- | --- | --- |
| `llm/` | Le serveur du modèle, un backend par type de machine (`metal`, `cuda`, `cpu`). | [`llm/fr-README.md`](llm/fr-README.md) |
| `openhands/` | Confiez une **tâche entière** à un agent autonome qui l'exécute seul. | [`openhands/fr-README.md`](openhands/fr-README.md) |
| `opencode/` | **Codez vous-même**, assisté par l'agent, dans votre terminal (recommandé). | [`opencode/fr-README.md`](opencode/fr-README.md) |
| `openwebui/` | **Discutez** dans votre navigateur, via une interface de chat auto-hébergée branchée sur n'importe quelle API compatible OpenAI. | [`openwebui/fr-README.md`](openwebui/fr-README.md) |
