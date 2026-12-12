# Installer Onyxia ANStat

Ce kit déploie une instance sur un serveur dédié Ubuntu 24.04 x86_64. Prévoir un accès administrateur par SSH, une IPv4 publique fixe, les droits sur la zone DNS, les ports TCP 80 et 443 ouverts et un accès sortant à Internet. Le dossier `modeles` doit rester à côté du script.

## 1. Installer Onyxia avec son apparence d’origine

Décompressez l’archive sur le serveur. Dans le dossier `Onyxia-ANStat`, ouvrez une session SSH interactive, puis lancez le questionnaire de préparation.

```bash
bash script-starter.sh --plan
```

Ce mode affiche les trois entrées A à publier et quitte sans modifier le serveur. Pour lancer l’installation, renseignez les mêmes valeurs et tapez `INSTALLER` à l’écran de confirmation.

```bash
sudo bash script-starter.sh
```

| Question | Information à renseigner |
|---|---|
| Adresse du portail | Nom DNS complet que les utilisateurs ouvriront, par exemple `onyxia.exemple.ci`. |
| Adresse de connexion | Nom DNS complet de Keycloak, par exemple `auth.onyxia.exemple.ci`. Entrée conserve la suggestion. |
| Domaine des sessions | Suffixe des adresses RStudio et Jupyter, par exemple `lab.onyxia.exemple.ci`. Saisissez-le sans `*.`. |
| IPv4 publique | Adresse affichée dans la console de l’hébergeur. Les trois entrées A doivent pointer vers cette même adresse. |
| Courriel de contact | Adresse technique en mesure de recevoir les communications liées aux certificats. |

## Intervention dans la zone DNS

Créez les trois entrées A annoncées par le programme. Le kit vérifie la résolution publique et détecte les entrées AAAA incompatibles avec cette installation IPv4.

Pour le certificat générique des sessions, le programme affichera le **nom complet du TXT et sa valeur**. Publiez le TXT chez votre fournisseur DNS puis appuyez sur Entrée. L’installateur contrôle sa visibilité avant de poursuivre. Laissez en place les autres valeurs TXT déjà présentes sur ce nom. Vous pouvez retirer la valeur de ce défi une fois le certificat émis.

## Vérifier l’installation de base

Le programme affiche l’adresse du portail et celle de Keycloak. Pour accéder à la console, utilisez le compte initial `onyxia-admin` dans le realm `master`. Le mot de passe généré est enregistré dans le fichier protégé `/opt/onyxia/identity/.env`, sous la clé `ADMIN_PASSWORD`. Consultez cette valeur localement avec les droits root et conservez-la dans le coffre de l’équipe.

Créez un compte de recette dans le realm `datalab`. Séparez l’identifiant interne de l’adresse e-mail. Par exemple, mettez `prenom-nom` dans **Username** et `prenom.nom@exemple.ci` dans **Email**. Pour l’identifiant interne, utilisez des lettres minuscules, des chiffres et éventuellement des tirets entre deux caractères. Les utilisateurs pourront se connecter avec leur adresse e-mail. Testez la connexion puis les sessions RStudio et Jupyter.

L’inscription publique est fermée. Configurez le SMTP dans Keycloak si vous souhaitez envoyer les invitations par courriel. Le stockage des sessions est local au serveur. Organisez les sauvegardes et testez leur restauration avant la mise en service.

## 2. Appliquer la charte ANStat

Une fois le portail et la connexion vérifiés, restez dans le dossier du kit et exécutez cette commande.

```bash
sudo bash appliquer-charte-anstat.sh
```

Le script active le logo, les couleurs, les contenus d’accueil ANStat et le français sur le portail. Il applique également le thème français de connexion dans Keycloak. Le redémarrage éventuel du service de connexion est bref. Les comptes et les volumes de travail restent en place. Le script utilise le compte initial `onyxia-admin` configuré par l’installation. Exécutez cette étape avant de remplacer ce compte ou de changer ses identifiants.

Actualisez le portail pour vérifier le résultat. En cas d’interruption, corrigez l’erreur affichée et relancez le script de personnalisation. Relancer le script d’installation pour une reprise ou un renouvellement conserve la charte déjà appliquée.

## Reprendre et renouveler

En cas d’interruption, corrigez l’erreur affichée et relancez `sudo bash script-starter.sh`. Dès que le DNS initial est validé, l’installateur enregistre les paramètres dans `/opt/onyxia/installation-parametres` pour permettre la reprise. Cette reprise concerne le même serveur et les mêmes domaines. Le kit refuse de reprendre un dossier `/opt/onyxia` créé par un autre déploiement.

Les certificats du portail et de Keycloak utilisent le renouvellement HTTP de Certbot. Pour renouveler le certificat générique des sessions, relancez l’installateur depuis un terminal lorsque Certbot indique qu’il approche de l’expiration. Publiez le nouveau TXT si le programme le demande. Le renouvellement DNS générique requiert une intervention humaine dans ce kit.

## Périmètre de validation

Versions du pilote utilisées par le kit. Onyxia Helm 12.1.2, k3d 5.9.0, K3s 1.35.5, Helm 4.3.3, Keycloak 26.8.2 et PostgreSQL 17. Le questionnaire et la génération des fichiers ont été vérifiés localement. Faites la première installation complète sur un serveur de recette avant toute mise en service.

[Projet Onyxia](https://github.com/InseeFrLab/onyxia) · [Sources et sommes de contrôle k3d](https://github.com/k3d-io/k3d/releases/expanded_assets/v5.9.0) · [Sources et sommes de contrôle Helm](https://github.com/helm/helm/releases/tag/v4.3.3)
