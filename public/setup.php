<?php

declare(strict_types=1);

// DEV2: l'initialisation des comptes est uniquement locale (CLI).
// Ne pas rediriger vers le CLI ni exposer de jeton par HTTP.
http_response_code(410);
header('Content-Type: text/plain; charset=UTF-8');
header('Cache-Control: no-store, private');
header('X-Content-Type-Options: nosniff');
echo "L'assistant d'installation Web n'est plus disponible.\n";
