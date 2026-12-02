# Vérification

- Mac Apple Silicon, Apple Clang 17, classic ld64 955.13, CMake. La suite portable teste association, rejet d’une preuve ou signature invalide, encodage, cadencement, interruptions de socket, parser mDNS et transport loopback.
- Sonos One autorisée sur le réseau local. Le récepteur a accepté SRP/HAP, le canal de contrôle chiffré, puis le flux RTP/ALAC. Le propriétaire a confirmé les bips du Mac et l’émetteur a fermé la session.
- Le binaire iOS est contrôlé avec `file`, `lipo`, `otool` et `nm`. Le SDK iPhoneOS 9.3 local est utilisé pour compiler avec cible iOS 6.0. Le 4S a signalé un échec au chargement de NSNetService avec l’alpha.1, puis un import libc++abi indisponible dans cette bibliothèque pour l’alpha.2. L’outil de diagnostic USB a confirmé que les symboles C++ concernés sont visibles globalement sous iOS 6.1.3. L’alpha.3 utilise ce mécanisme de résolution pour les seuls symboles concernés. L’alpha.3 s’est ouverte sur le 4S et le signal de test vers la Sonos One a été entendu lors d’un essai séparé, avec l’émetteur Mac à l’arrêt.
- `dpkg-deb` vérifie l’arborescence et l’en-tête gzip. Les fichiers APT sont contrôlés par `python3 scripts/verify-repo.py build/repo`.
- Durée de fonctionnement d’une heure, mémoire, consommation CPU et batterie sur le téléphone restent à mesurer.
