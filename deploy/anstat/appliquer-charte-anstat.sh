#!/usr/bin/env bash
set -Eeuo pipefail
umask 077

kit=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
destination=/opt/onyxia
theme_source=$kit/modeles/anstat

fail() { printf '\n%s\n' "$*" >&2; exit 1; }
step() { printf '\n== %s ==\n' "$*"; }

case "${1:-}" in
  --help|-h)
    printf '%s\n' 'sudo bash appliquer-charte-anstat.sh   Personnaliser une installation Onyxia opérationnelle.'
    exit 0 ;;
  '') ;;
  *) fail 'Option inconnue. Utilisez --help.' ;;
esac

[[ $EUID == 0 ]] || fail 'Relancez avec sudo bash appliquer-charte-anstat.sh.'
[[ -f $destination/installation-parametres && -f $destination/kubeconfig && -x $destination/bin/helm ]] ||
  fail 'Terminez d’abord l’installation Onyxia avec script-starter.sh.'
[[ -f $theme_source/anstat-values.json &&
   -f $theme_source/identity-theme/anstat/login/theme.properties &&
   -f $kit/modeles/identity/compose.override.yaml ]] || fail 'Le kit de personnalisation est incomplet.'
exec 9>/run/lock/onyxia-anstat-installer.lock
flock -n 9 || fail 'Une autre opération Onyxia est en cours.'
{
  read -r portal
  read -r auth
} < "$destination/installation-parametres"
cd "$destination"
export KUBECONFIG=$destination/kubeconfig
helm=("$destination/bin/helm")
kube() { docker exec -i k3d-onyxia-server-0 kubectl "$@"; }

step 'Vérifier l’installation Onyxia'
"${helm[@]}" status onyxia -n onyxia -o json | python3 -c '
import json, sys
status = json.load(sys.stdin)
if status["info"]["status"] != "deployed":
    sys.exit("La version Onyxia installée doit être en état deployed.")
'
curl -fsS --max-time 15 "https://$portal/api/public/healthcheck" -o /dev/null
trap 'status=$?; printf "\nApplication interrompue à la ligne %s (%s). Corrigez l’erreur indiquée et relancez le même script.\n" "$LINENO" "$status" >&2' ERR

step 'Appliquer le logo, les couleurs et le français sur le portail'
install -d -m 0700 anstat
cp -a "$theme_source/." anstat/
find anstat/identity-theme/anstat -type d -exec chmod 0755 {} +
find anstat/identity-theme/anstat -type f -exec chmod 0644 {} +
python3 - <<'PYTHON' | kube apply --server-side -f -
from base64 import b64encode
import json
from pathlib import Path

root = Path("anstat")
values = json.loads((root / "anstat-values.json").read_text())
[name] = [volume["configMap"]["name"] for volume in values["web"]["extraVolumes"]
          if "configMap" in volume]
assets = {
    item.name: b64encode(item.read_bytes()).decode("ascii")
    for item in (root / "portal").iterdir() if item.is_file()
}
print(json.dumps({
    "apiVersion": "v1", "kind": "ConfigMap",
    "metadata": {"name": name, "namespace": "onyxia"},
    "binaryData": assets,
}))
PYTHON
"${helm[@]}" upgrade onyxia onyxia/onyxia -n onyxia --version 12.1.2 \
  --reuse-values -f anstat/anstat-values.json --wait --timeout 10m

step 'Appliquer le thème et le français à l’écran de connexion'
# Le montage du thème peut recréer le conteneur Keycloak. Le volume PostgreSQL
# et le fichier d’identifiants Compose restent en place.
install -m 0644 "$kit/modeles/identity/compose.override.yaml" identity/compose.override.yaml
(
  cd identity
  docker compose up -d
  curl -fsS --retry 36 --retry-all-errors --retry-delay 5 --max-time 8 \
    "https://$auth/realms/datalab/.well-known/openid-configuration" -o /dev/null
  docker compose exec -T keycloak sh -s <<'KEYCLOAK'
set -eu
umask 077
admin_config=$(mktemp -d)
trap 'rm -rf -- "$admin_config"' EXIT
kc() { /opt/keycloak/bin/kcadm.sh "$@" --config "$admin_config/config"; }
kc config credentials --server http://127.0.0.1:8080 --realm master \
  --user "$KC_BOOTSTRAP_ADMIN_USERNAME" --password "$KC_BOOTSTRAP_ADMIN_PASSWORD"
kc update realms/datalab -s loginTheme=anstat -s internationalizationEnabled=true \
  -s 'supportedLocales=["fr","en"]' -s defaultLocale=fr
kc get realms/datalab --fields loginTheme,defaultLocale
KEYCLOAK
)
curl -fsS --max-time 15 "https://$portal/anstat/logo.png" -o /dev/null
curl -fsS --max-time 15 "https://$portal/api/public/healthcheck" -o /dev/null
step 'Charte ANStat appliquée'
printf 'Portail  https://%s/\nActualisez le navigateur pour afficher le thème.\n' "$portal"
