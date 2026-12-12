# Installation d’Onyxia ANStat

Ce dépôt contient le kit de déploiement interactif présenté en démonstration. Il cible un serveur dédié **Ubuntu 24.04 x86_64** avec une IPv4 publique, des droits administrateur et un accès à la zone DNS.

## Déroulé de la démonstration

Présenter d’abord Onyxia avec son logo et ses réglages visuels d’origine, puis appliquer la charte ANStat.

1. Ouvrir le [guide de configuration DNS](docs/Guide-configuration-DNS-Onyxia-ANStat.pdf) et préparer les trois entrées A de l’environnement de recette.
2. Cloner le fork sur le serveur ou télécharger son archive ZIP. Depuis la racine du dépôt, ouvrir le répertoire du kit et lancer le questionnaire de préparation.

   ```bash
   cd deploy/anstat
   bash script-starter.sh --plan
   ```

3. Lorsque les entrées DNS répondent et que les ports TCP 80 et 443 sont accessibles, installer Onyxia avec son apparence d’origine.

   ```bash
   sudo bash script-starter.sh
   ```

4. À la demande de Let’s Encrypt, publier le TXT affiché dans le terminal. Le script vérifie sa présence et poursuit.
5. Ouvrir le portail et vérifier le logo Onyxia. Se connecter avec un compte de recette et lancer RStudio puis Jupyter.
6. Depuis le même dossier, appliquer la charte ANStat.

   ```bash
   sudo bash appliquer-charte-anstat.sh
   ```

7. Actualiser le portail et vérifier le logo, les couleurs, le français et le fond noir en mode sombre. La console de connexion peut être brièvement indisponible pendant le redémarrage de Keycloak. Voir la [notice du kit](LISEZ-MOI.md) pour le détail.

## Fichiers

- [script-starter.sh](script-starter.sh) installe Onyxia avec son apparence d’origine.
- [appliquer-charte-anstat.sh](appliquer-charte-anstat.sh) personnalise le portail et la connexion après l’installation. Conserver les scripts auxiliaires et le dossier `modeles` à côté.
- [Guide DNS](docs/Guide-configuration-DNS-Onyxia-ANStat.pdf) présente les enregistrements à créer et les champs à renseigner.
- [LISEZ-MOI.md](LISEZ-MOI.md) décrit les prérequis, la reprise et le renouvellement des certificats.

Le questionnaire et la génération des configurations ont été vérifiés. L’installation complète sur un serveur de recette reste à valider.

[Projet Onyxia](https://github.com/InseeFrLab/onyxia) et [licence MIT du projet](https://github.com/InseeFrLab/onyxia/blob/main/LICENSE).
