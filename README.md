# Value Brainrot V2

Prototype indépendant de calculateur de trades Roblox, en HTML/CSS/JavaScript sans dépendances. Les valeurs d'objets sont saisies manuellement : aucun cours réel n'est fourni. Le résultat est une comparaison arithmétique, pas une garantie de la valeur d'un objet.

## Utilisation
Ouvrir index.html dans un navigateur. Ajouter les objets de chaque côté, leur valeur unitaire (ex. 150K, 1,5M, 2B), et leur quantité. WIN = valeur reçue supérieure ; FAIR = différence à ±5 % du total donné ; LOSS = valeur reçue inférieure. Les entrées invalides empêchent le verdict. L'exemple est explicitement fictif.

## Données
Aucun serveur, compte, raccourci, identifiant Roblox ni installation. Données enregistrées localement dans le navigateur, si disponible. Réinitialisation possible.

Ce prototype n'est ni affilié à Roblox ni un remplacement déjà publié du dépôt initial. Les valeurs réelles resteraient à vérifier avant de créer un catalogue live.

## Tests
Exécuter node test.cjs avec Node.js (aucune dépendance à installer). 32 cas de validation du calcul manuel, des formats de valeurs, des quantités et des verdicts.

## Status / English
An AI-assisted, browser-only Roblox trade value calculator. Manual values, local browser storage, no account integration or live price feed. This is a working prototype, not a market-data service.
