# Android : clé de signature

Le `.apk` d'une version publiée est signé par la clé de release. **Qui perd la clé ne peut plus mettre à jour les copies installées** : sauvegardez le dossier de la clé (gestionnaire de mots de passe, disque externe).

## Créer la clé (une fois, sur votre PC)

Il faut `keytool` (tout JDK, par exemple `jbr/bin` d'Android Studio) et `gh` connecté avec le droit d'écrire les secrets du dépôt.

```
tools/android_key_setup.sh <dossier hors du dépôt> [propriétaire/dépôt]
```

Le script crée le keystore et un mot de passe aléatoire dans le dossier, puis pose les secrets `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD` et `ANDROID_KEY_ALIAS` sur le dépôt de code. Rien n'est affiché ni commité.

## À la publication

`release.yml` signe le `.apk` avec ces secrets. Sans eux, la version sort sans `.apk` (avertissement dans le journal).

## Changer de clé

Les copies de test (clé de debug) ne se mettent pas à jour par-dessus un `.apk` signé par la clé de release : désinstaller d'abord (les parties enregistrées sur le téléphone sont perdues, une seule fois).

## Copie de debug (éditeur)

Le préréglage « Android Debug » (déploiement en un clic depuis Godot) installe une appli à part : id `com.tirmiedrollion.game.debug`, nom « TM Debug », icône avec bandeau orange. Elle cohabite avec l'appli de release (`com.tirmiedrollion.game`) et a ses propres parties enregistrées. Le préréglage « Android » (release, signé par la clé de release) n'est plus lançable depuis l'éditeur.
