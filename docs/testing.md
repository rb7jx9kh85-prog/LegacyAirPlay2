# Vérification

- Mac Apple Silicon, Apple Clang 17, classic ld64 955.13, CMake. La suite portable teste association, rejet d’une preuve ou signature invalide, encodage, cadencement, interruptions de socket, parser mDNS et transport loopback.
- Sonos One autorisée sur le réseau local. Le récepteur a accepté SRP/HAP, le canal de contrôle chiffré, puis le flux RTP/ALAC. Le propriétaire a confirmé les bips du Mac et l’émetteur a fermé la session.
- Le binaire iOS est contrôlé avec `file`, `lipo`, `otool` et `nm`. Le SDK iPhoneOS 9.3 local est utilisé pour compiler avec cible iOS 6.0. Le test iPhone 4S a confirmé la fermeture de l’alpha.1 au chargement de NSNetService. L’alpha.2, installée par USB sur le même iPhone, a ouvert l’interface, découvert la Sonos One et envoyé le signal audible.
- `dpkg-deb` vérifie l’arborescence et l’en-tête gzip. Les fichiers APT sont contrôlés par `python3 scripts/verify-repo.py build/repo`.
- Durée de fonctionnement d’une heure, mémoire, consommation CPU et batterie sur le téléphone restent à mesurer.
