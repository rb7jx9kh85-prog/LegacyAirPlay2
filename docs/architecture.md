# Architecture

Le moteur portable contient la session RTSP, la crypto HAP, le transport RTP, le traitement des événements et le cadencement. La version macOS utilise l’hôte POSIX du projet amont. Sur iPhone, Foundation gère Bonjour et AudioToolbox convertit en PCM 44,1 kHz, 16 bits stéréo. Un thread de travail pilote le décodeur, le tampon d’environ 32 Kio de PCM et les sockets. Le thread UIKit traite la sélection, le code, la mise à jour d’état et l’arrêt. La session s’arrête lorsque l’application passe en arrière-plan.

Le code d’association saisi est conservé le temps de la négociation. Le trousseau protège les informations d’association persistantes et l’identité générée localement. L’app ne demande aucun identifiant de compte Apple, n’envoie aucune donnée vers un service distant et se connecte à l’enceinte sélectionnée sur le réseau local.

La prochaine étape système exige d’observer les sélecteurs et fournisseurs de routes sur le runtime exact, puis de choisir un point de récupération PCM autorisé dont la défaillance laisse Musique et SpringBoard disponibles. Le diagnostic ne repose sur aucun hook ni daemon.
