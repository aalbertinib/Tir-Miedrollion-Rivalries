# Tir-Miedrollion : Rivalries 0.9.2

## Mise à jour automatique sur Android
- Le jeu vérifie les mises à jour aussi quand on revient dans l'appli, et plus seulement au lancement.
- « Installer » met à jour dans l'appli, sans passer par une page web : le jeu vérifie la signature du .apk, le télécharge (avec sa progression) puis le passe à Android. Une seule autorisation à donner la première fois (« Installer des applis inconnues »).
- Si Android demande quand même une confirmation, ou si l'installation silencieuse n'est pas possible, le .apk va au téléchargeur d'Android (deux touches). Téléchargement bloqué 30 s : abandon avec « Réessayer ».
- Un .apk sans la bonne signature est refusé.

## À savoir
- Les téléphones en 0.9.0 ou 0.9.1 n'ont pas encore ce code : installer ce .apk à la main une dernière fois. Ensuite les mises à jour suivent toutes seules.
- Compatible en ligne avec 0.9.0 et 0.9.1 (protocole inchangé, à vérifier au premier essai).
