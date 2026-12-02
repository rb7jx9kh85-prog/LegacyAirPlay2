# Spotify6 AirPlay

Une variante expérimentale de Spotify6 intègre le moteur AirPlay 2 dans l’écran de lecture. Elle est construite à partir du [commit Spotify6 1.2.2](https://github.com/iKiWY/Spotify6/tree/e9d7da7860d2211741434b4e917f8a62eefe5c68), sous GPL-3.0. Le correctif est dans `integrations/spotify6/upstream.patch`. Le moteur LegacyAirPlay 2 conserve ses avis Apache-2.0 et les licences de ses composants tiers.

Le bouton **AirPlay** ouvre le sélecteur UIKit de l’application. La cible **iPhone** arrête la session réseau. Le flux ne quitte le lecteur qu’une fois la session AirPlay 2 authentifiée. La callback AudioQueue fournit les échantillons PCM stéréo 16 bits à 44,1 kHz déjà produits pour la sortie par Spotify6. Les blocs que le moteur accepte sont mis en silence dans la copie locale de l’AudioQueue. Les formats hors cible et les débordements rendent la main à la sortie locale. Les modifications n’interviennent pas dans l’authentification à Spotify, le décodage des fichiers, leur stockage ou le traitement des clés.

Cette version a son propre identifiant d’app, une icône bleue et un compte d’application séparé. Elle s’installe à côté de Spotify6. Spotify6 indique qu’un compte Premium est nécessaire. Le sélecteur AirPlay global d’iOS 6 reste hors du périmètre de cette intégration.

## Construction

Indiquez le SDK iPhoneOS 9.3 local avec `IOS_SDK`, puis lancez `make spotify6`. Le script construit les dépendances du commit Spotify6 sélectionné, applique le correctif et génère `build/Spotify6-AirPlay.ipa` en ARMv7, cible iOS 6.0. L’IPA se teste via AppSync et le service USB sur le 4S identifié.

## Essai sur iPhone 4S

La compilation 1.2.4 a été installée par USB sur un iPhone 4S sous iOS 6.1.3. Dans Spotify6 AirPlay, l’utilisateur a sélectionné une Sonos One et a confirmé avoir entendu un morceau. Le journal USB de l’application confirmait l’établissement de la session AirPlay 2 et la réception de buffers audio du lecteur. L’émetteur de test sur Mac était à l’arrêt. Les quatre tests portables, dont celui du tampon et du repli vers l’iPhone, ont réussi.

La reprise après interruption, le passage d’un morceau à l’autre et les commandes à distance restent à vérifier.

## Volume

Les deux thèmes de l’écran de lecture proposent le curseur de volume iOS. Quand Spotify6 AirPlay envoie un morceau à une enceinte, le volume média du téléphone pilote aussi le volume AirPlay de l’enceinte. La session démarre au niveau média déjà choisi sur l’iPhone.

Sous iOS 6, appuyez deux fois sur Home pendant la lecture, puis faites deux glissements vers la droite sur la barre du multitâche pour afficher le curseur. Le lecteur et ce curseur partagent le même volume. [Guide de l’iPhone sous iOS 6](https://cdsassets.apple.com/live/6GJYWVAV/user/ma1658_iphone_ios6_user_guide.pdf#page=60)

Sur l’iPhone 4S sous iOS 6.1.3, l’utilisateur a confirmé que la compilation 1.2.5 modifiait le volume de la Sonos One depuis les deux curseurs pendant la lecture d’un morceau. Les journaux USB confirmaient l’envoi des changements de niveau au cours de la session.
