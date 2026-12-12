#!/usr/bin/env bash
set -euo pipefail
record="_acme-challenge.${CERTBOT_DOMAIN#\*.}"
while true; do
  cat >&2 <<EOF

Validation du certificat des sessions
Ouvrez l’interface DNS de votre domaine et ajoutez cet enregistrement.
  Type  TXT
  Nom   $record
  Valeur  $CERTBOT_VALIDATION

Si l’interface ajoute le domaine automatiquement, renseignez seulement
la partie avant le nom de votre zone. N’écrasez pas un TXT existant.
EOF
  read -r -p 'Appuyez sur Entrée après la publication, ou faites Ctrl+C pour quitter. ' </dev/tty
  txt=$(dig +short +time=3 +tries=2 @1.1.1.1 TXT "$record")
  if printf '%s\n' "$txt" | tr -d '"' | grep -Fxq -- "$CERTBOT_VALIDATION"; then
    printf 'TXT vérifié sur le résolveur public Cloudflare.\n' >&2
    exit 0
  fi
  printf 'Le TXT attendu est encore invisible. Vérifiez le nom et réessayez après propagation.\n' >&2
done
