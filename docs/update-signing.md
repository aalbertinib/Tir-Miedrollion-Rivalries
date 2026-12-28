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

## Android : le .apk

`release.yml` signe aussi le `.apk` avec la même clé (une ligne `tm-sig` dans les notes, pas de fichier à côté). Sur le téléphone, le jeu vérifie cette signature sur le sha256 annoncé **avant** tout téléchargement : absente ou fausse, rien n'est téléchargé, installé ni ouvert. Le fichier que le jeu télécharge lui-même doit ensuite avoir ce sha256. Android refuse de toute façon une mise à jour qui ne porte pas la clé de l'appli installée.

- Signature valide, Android 12 ou plus, l'utilisateur a autorisé « Installer des applis inconnues » pour le jeu (une seule fois, le jeu ouvre la page des réglages) : mise à jour dans une session `PackageInstaller` sans confirmation (`scripts/app/apk_installer.gd`, permissions `REQUEST_INSTALL_PACKAGES` et `UPDATE_PACKAGES_WITHOUT_USER_ACTION` des préréglages Android). Si Android veut quand même une confirmation, le jeu abandonne la session au bout de 25 s et passe au chemin suivant.
- Sinon : le `.apk` va au téléchargeur d'Android (notification, deux touches), ou au navigateur s'il ne répond pas. Jamais une page web. Sur ce chemin le jeu ne revoit pas le fichier reçu : restent la signature du sha256 annoncé, l'adresse GitHub en https et la clé vérifiée par Android.
- Téléchargement sans nouvel octet pendant 30 s : abandonné, avec un message et « Réessayer ».
- Test : un export de débogage portant `tir_miedrollion/update/test_base` lit `releases.json` et les fichiers dans ce dossier (jamais dans une version publiée : ignoré hors export de débogage).
