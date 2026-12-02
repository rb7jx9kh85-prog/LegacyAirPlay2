# Installation et désinstallation

L’alpha cible un iPhone 4S jailbreaké sous iOS 6.1.3, avec Cydia rootful. Pour consulter les fichiers de distribution, ouvrez la [page du paquet](https://rb7jx9kh85-prog.github.io/LegacyAirPlay2/).

Dans Cydia, ajoutez la source HTTPS dans **Sources → Modifier → Ajouter**. Recherchez **LegacyAirPlay 2 (Diagnostic)**, puis installez le paquet. Si la source ne s’actualise pas, conservez la vérification TLS et consultez l’état de validation dans la [matrice](compatibility.md). Vous pouvez télécharger le .deb depuis le Mac, vérifier le SHA-256 publié dans la release, puis transférer le fichier par un canal USB authentifié et utiliser `dpkg -i` avec un accès root déjà configuré.

Une installation par IPA de développement et l’installation système par .deb utilisent le même identifiant d’app. Désinstallez d’abord l’IPA d’essai si elle est déjà présente. L’app de diagnostic peut ensuite être ouverte depuis l’écran d’accueil. Sélectionnez votre enceinte et lancez le test. Pour un fichier local non protégé, passez par le partage de fichiers USB avant d’actualiser la liste dans l’application.

Pour retirer l’app, effacez éventuellement les associations locales dans l’app, puis utilisez **Modifier → Supprimer** dans Cydia, ou `dpkg -r com.alpinia.legacyairplay2`. Une IPA installée par USB se retire depuis l’écran d’accueil, ou via le service d’installation USB sur l’appareil cible identifié.

La chaîne HTTPS observée sur GitHub Pages remonte à ISRG Root X1. Sur une installation d’iOS 6 avec les seules racines d’origine, utilisez le paquet et le SHA-256 depuis le Mac si Cydia rejette la chaîne. La clé d’archive RSA publiée porte l’empreinte `71418C855A6FCCB80BE500494AF169EF4568192B`. La signature OpenPGP protège les index et les empreintes des paquets.
