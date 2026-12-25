# Mises à jour PC : signature

Depuis la 0.8.0, le jeu n'installe une mise à jour que si son archive porte la signature du jeu : signature RSA (SHA-256) faite par la clé privée, vérifiée avec la clé publique de `scripts/app/update_key.gd`. Sans signature, ou si elle ne correspond pas, rien n'est installé et la page de la version s'ouvre. Une 0.7.0 se met à jour vers la 0.8.0 comme avant (elle ne lit pas la signature).

**Qui perd la clé privée ne peut plus mettre à jour les jeux installés** (il faudra une installation à la main) : sauvegardez son dossier.

## Créer la clé (une fois, sur votre PC, dans Git Bash)

`bash tools/update_key_setup.sh <dossier hors du dépôt> [propriétaire/dépôt]` crée la clé dans le dossier, pose le secret `UPDATE_SIGNING_KEY` sur le dépôt de code et écrit la clé publique dans `build/update_key.pub.pem`. Ensuite `bash tools/update_key_setup.sh --gd build/update_key.pub.pem` l'écrit dans `scripts/app/update_key.gd`, à commiter.

## Où est la signature

- Dès la 0.8.1 : une ligne cachée par archive à la fin des notes de version, `<!-- tm-sig <archive> <base64> -->` (invisible sur la page). Le jeu la lit d'abord.
- La 0.8.0 ne lit que les fichiers `<archive>.zip.sig` à côté des zips. `SIG_ASSETS: "true"` dans `release.yml` les garde. Tant qu'il peut rester des joueurs en 0.8.0, gardez-les : une 0.8.0 prend la plus haute version publiée et refuse de l'installer sans `.sig` (elle ouvre alors la page, installation à la main). Les retirer au plus tôt à la version qui suit la 0.8.1.

## À la publication

`release.yml` signe chaque archive, écrit la signature dans les notes (et le `.sig` à côté tant que `SIG_ASSETS` vaut `true`). Publication arrêtée si le secret manque ou ne correspond pas à la clé publique du jeu ; la version reste en brouillon s'il manque une signature. Les builds d'essai sans secret sortent sans signature (avertissement).
