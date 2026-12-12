#!/usr/bin/env bash
set -Eeuo pipefail
umask 077

kit=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
destination=/opt/onyxia
plan=false
case "${1:-}" in
  --plan) plan=true ;;
  --help|-h)
    printf '%s\n' 'sudo bash script-starter.sh    Installer sur Ubuntu 24.04' 'bash script-starter.sh --plan   Préparer les paramètres sans modifier le serveur'
    exit 0 ;;
  '') ;;
  *) printf 'Option inconnue. Utilisez --help.\n' >&2; exit 2 ;;
esac
if (( $# > 1 )); then exit 2; fi

fail() { printf '\n%s\n' "$*" >&2; exit 1; }
step() { printf '\n== %s ==\n' "$*"; }
valid_host() {
  local label
  local -a labels
  [[ ${#1} -le 253 && $1 == *.* && $1 != *. ]] || return 1
  IFS=. read -r -a labels <<< "$1"
  for label in "${labels[@]}"; do
    [[ $label =~ ^[a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?$ ]] || return 1
  done
}
valid_ipv4() {
  local octet
  local -a octets
  [[ $1 =~ ^([0-9]{1,3}\.){3}[0-9]{1,3}$ ]] || return 1
  IFS=. read -r -a octets <<< "$1"
  for octet in "${octets[@]}"; do
    [[ $octet == 0 || $octet != 0* ]] && ((10#$octet <= 255)) || return 1
  done
}
ask() {
  local label=$1 explanation=$2 example=$3 validator=$4 default=${5:-}
  printf '\n%s\n%s\nExemple  %s\n' "$label" "$explanation" "$example" >&2
  while true; do
    if [[ -n $default ]]; then
      read -r -p "À renseigner [$default] " answer || exit 1
      answer=${answer:-$default}
    else
      read -r -p 'À renseigner  ' answer || exit 1
    fi
    if "$validator" "$answer"; then printf '%s' "$answer"; return; fi
    printf 'Valeur invalide. Reprenez le format de l’exemple.\n' >&2
  done
}
valid_email() { [[ $1 =~ ^[A-Za-z0-9_+.%~-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$ ]]; }

step 'Onyxia ANStat — assistant de déploiement'
[[ -t 0 && -t 1 ]] || fail 'Lancez le programme depuis un terminal interactif.'
if ! $plan; then
  [[ $EUID == 0 ]] || fail 'Relancez avec sudo bash script-starter.sh.'
  [[ -r /etc/os-release ]] || fail 'Ubuntu 24.04 est requis.'
  source /etc/os-release
  [[ $ID == ubuntu && $VERSION_ID == 24.04 ]] || fail 'Ce kit cible Ubuntu 24.04.'
  case "$(uname -m)" in
    x86_64) architecture=amd64 ;;
    *) fail 'Ce kit reproduit le pilote sur Ubuntu 24.04 x86_64.' ;;
  esac
  # Le verrou couvre aussi le premier lancement, avant la création du dossier.
  exec 9>/run/lock/onyxia-anstat-installer.lock
  flock -n 9 || fail 'Une autre installation est en cours.'
fi

if ! $plan && [[ -f $destination/installation-parametres ]]; then
  {
    read -r portal
    read -r auth
    read -r lab
    read -r server_ip
    read -r acme_email
  } < "$destination/installation-parametres"
  valid_host "$portal" && valid_host "$auth" && valid_host "$lab" &&
    valid_ipv4 "$server_ip" && valid_email "$acme_email" ||
    fail 'Les paramètres de reprise sont invalides. Vérifiez le fichier installation-parametres.'
  printf 'Reprise avec les paramètres enregistrés.\n'
else
  if ! $plan && [[ -e $destination || -L $destination ]]; then
    fail '/opt/onyxia existe déjà. Ce kit s’installe sur un nouveau serveur ou reprend une installation qu’il a créée.'
  fi
  portal=$(ask '1. Adresse du portail' 'Saisissez le nom DNS complet que les utilisateurs ouvriront. N’ajoutez ni https:// ni barre oblique.' 'onyxia.exemple.ci' valid_host)
  auth=$(ask '2. Adresse de connexion' 'Saisissez le nom DNS complet de Keycloak. Entrée conserve le sous-domaine suggéré.' 'auth.onyxia.exemple.ci' valid_host "auth.$portal")
  lab=$(ask '3. Domaine des sessions RStudio et Jupyter' 'Saisissez le suffixe commun des sessions, sans *. Le programme ajoute le joker pour le DNS et le certificat.' 'lab.onyxia.exemple.ci' valid_host "lab.$portal")
  server_ip=$(ask '4. IPv4 publique du serveur' 'Copiez l’IPv4 publique indiquée par votre hébergeur. Le programme la compare aux entrées DNS.' '203.0.113.10' valid_ipv4)
  acme_email=$(ask '5. Courriel de contact pour les certificats' 'Indiquez une adresse opérationnelle suivie par l’équipe technique. Elle sera transmise à Let’s Encrypt lors de la demande.' 'technique@exemple.ci' valid_email)
fi

[[ $portal != "$auth" && $portal != "$lab" && $auth != "$lab" ]] ||
  fail 'Les trois noms DNS doivent être distincts.'
for host in "$portal" "$auth"; do
  [[ $host != *."$lab" ]] || fail 'Le portail et Keycloak doivent être en dehors du domaine des sessions.'
done
step 'Paramètres et enregistrements DNS à prévoir'
printf '  A  %-45s %s\n' "$portal" "$server_ip" "$auth" "$server_ip" "*.$lab" "$server_ip"
printf 'Contact Let’s Encrypt  %s\n' "$acme_email"
printf 'Faites pointer ces trois entrées vers le serveur. Pour ce profil IPv4, retirez les AAAA correspondants.\n'
printf 'Ouvrez TCP 80 et 443 sur le pare-feu du serveur et chez l’hébergeur.\n'
if $plan; then exit 0; fi
printf 'Serveur cible Ubuntu 24.04. Le programme installe des paquets et configure Nginx, Docker et Kubernetes.\n'
read -r -p 'Tapez INSTALLER pour continuer  ' confirmation
[[ $confirmation == INSTALLER ]] || fail 'Installation annulée.'
trap 'status=$?; printf "\nÉchec à la ligne %s (%s). Corrigez le problème indiqué puis relancez le même installateur.\n" "$LINENO" "$status" >&2' ERR

step 'Installer les dépendances'
apt-get update
apt-get install -y docker.io docker-compose-v2 nginx certbot dnsutils curl openssl python3
systemctl enable --now docker nginx

check_dns() {
  local host records
  for host in "$portal" "$auth" "verification-onyxia.$lab"; do
    records=$(dig @1.1.1.1 +short +time=3 +tries=2 A "$host") || return 1
    if [[ $records != "$server_ip" ]]; then
      printf 'DNS A pour %s. Attendu %s. Observé %s.\n' "$host" "$server_ip" "${records:-aucune réponse}" >&2
      return 1
    fi
    records=$(dig @1.1.1.1 +short +time=3 +tries=2 AAAA "$host") || return 1
    if [[ -n $records ]]; then
      printf 'Un AAAA est publié pour %s. Supprimez-le pour cette installation IPv4.\n' "$host" >&2
      return 1
    fi
  done
}
step 'Contrôler le DNS public'
until check_dns; do read -r -p 'Corrigez le DNS puis appuyez sur Entrée pour vérifier à nouveau. ' ; done

if [[ ! -f $destination/installation-parametres ]]; then
  if docker container inspect k3d-onyxia-server-0 >/dev/null 2>&1 || docker network inspect k3d-onyxia >/dev/null 2>&1; then
    fail 'Un cluster k3d onyxia existe déjà. Utilisez un serveur dédié à cette installation.'
  fi
  for site in onyxia-acme onyxia-auth onyxia-portal onyxia-lab; do
    for folder in sites-available sites-enabled; do
      if [[ -e /etc/nginx/$folder/$site || -L /etc/nginx/$folder/$site ]]; then
        fail "Configuration Nginx préexistante pour $site. Utilisez un serveur dédié."
      fi
    done
  done
  mkdir -m 0700 "$destination"
  printf '%s\n' "$portal" "$auth" "$lab" "$server_ip" "$acme_email" > "$destination/installation-parametres"
fi
python3 "$kit/configurer.py" "$kit/modeles" "$destination" "$portal" "$auth" "$lab"
install -m 0755 "$kit/validation-dns.sh" "$destination/validation-dns.sh"
cd "$destination"

publish_nginx() {
  local site
  for site in "$@"; do
    install -m 0644 "nginx/$site" "/etc/nginx/sites-available/$site"
    ln -sfn "/etc/nginx/sites-available/$site" "/etc/nginx/sites-enabled/$site"
  done
  nginx -t
  systemctl reload nginx
}
step 'Émettre et installer les certificats'
install -d -m 0755 /var/www/onyxia-acme
publish_nginx onyxia-acme
certbot certonly --webroot -w /var/www/onyxia-acme --non-interactive \
  --agree-tos --keep-until-expiring --email "$acme_email" \
  --cert-name "$portal" -d "$portal" -d "$auth"
certbot certonly --manual --preferred-challenges dns --non-interactive \
  --manual-auth-hook "$destination/validation-dns.sh" \
  --agree-tos --keep-until-expiring --email "$acme_email" \
  --cert-name onyxia-lab-wildcard -d "*.$lab"
publish_nginx onyxia-portal onyxia-auth onyxia-lab
install -d -m 0755 /etc/letsencrypt/renewal-hooks/deploy
printf '%s\n' '#!/bin/sh' 'nginx -t && systemctl reload nginx' > /etc/letsencrypt/renewal-hooks/deploy/onyxia-nginx
chmod 0755 /etc/letsencrypt/renewal-hooks/deploy/onyxia-nginx
systemctl enable --now certbot.timer

step 'Installer k3d et Helm'
download_dir=$(mktemp -d)
trap 'rm -rf -- "$download_dir"' EXIT
mkdir -p bin
if [[ ! -x bin/k3d ]]; then
  k3d_release=https://github.com/k3d-io/k3d/releases/download/v5.9.0
  k3d_binary=k3d-linux-$architecture
  curl -fsSL "$k3d_release/$k3d_binary" -o "$download_dir/$k3d_binary"
  (cd "$download_dir" && printf '%s  %s\n' '06d8f25bc3a971c4eb29e0ff08429b180402db0f4dec838c9eac427e296800a0' "$k3d_binary" | sha256sum --check)
  install -m 0755 "$download_dir/$k3d_binary" bin/k3d
fi
if [[ ! -x bin/helm ]]; then
  helm_archive=helm-v4.3.3-linux-$architecture.tar.gz
  curl -fsSL "https://get.helm.sh/$helm_archive" -o "$download_dir/$helm_archive"
  (cd "$download_dir" && printf '%s  %s\n' '6cdf79e68da335e67f615c89c9ff090ff4733dbfef5ee8fd5f93ffbdd7460656' "$helm_archive" | sha256sum --check)
  tar -xzf "$download_dir/$helm_archive" -C "$download_dir" "linux-$architecture/helm"
  install -m 0755 "$download_dir/linux-$architecture/helm" bin/helm
fi

step 'Démarrer Kubernetes et Keycloak'
if ! bin/k3d cluster list --no-headers | awk '$1 == "onyxia" {found=1} END {exit !found}'; then
  bin/k3d cluster create onyxia --servers 1 --agents 0 \
    --image rancher/k3s:v1.35.5-k3s1 --api-port 127.0.0.1:16443 \
    -p '127.0.0.1:18080:80@loadbalancer' --kubeconfig-update-default=false
else
  bin/k3d cluster start onyxia
fi
bin/k3d kubeconfig get onyxia > kubeconfig
export KUBECONFIG=$destination/kubeconfig
kube() { docker exec -i k3d-onyxia-server-0 kubectl "$@"; }
kube wait --for=condition=Ready node --all --timeout=180s

if [[ ! -f identity/.env ]]; then
  pg_password=$(openssl rand -hex 32)
  admin_password=$(openssl rand -hex 32)
  printf 'PG_PASSWORD=%s\nADMIN_PASSWORD=%s\n' "$pg_password" "$admin_password" > identity/.env.new
  mv -f identity/.env.new identity/.env
  unset pg_password admin_password
fi
chmod 0600 identity/.env
(cd identity && docker compose up -d)
issuer="https://$auth/realms/datalab"
curl --fail --silent --show-error --retry 36 --retry-all-errors --retry-delay 5 \
  --max-time 8 --connect-timeout 5 --resolve "$auth:443:127.0.0.1" \
  "$issuer/.well-known/openid-configuration" -o "$download_dir/oidc.json"
python3 -c 'import json, sys; assert json.load(open(sys.argv[1]))["issuer"] == sys.argv[2]' "$download_dir/oidc.json" "$issuer"

step 'Configurer la résolution interne et installer Onyxia'
gateway=$(docker network inspect k3d-onyxia --format '{{(index .IPAM.Config 0).Gateway}}')
valid_ipv4 "$gateway" || fail 'Passerelle IPv4 du cluster introuvable.'
curl -fsS --max-time 10 --resolve "$auth:443:$gateway" "$issuer/.well-known/openid-configuration" -o /dev/null
cat <<EOF | kube apply -f -
apiVersion: v1
kind: ConfigMap
metadata:
  name: coredns-custom
  namespace: kube-system
data:
  onyxia-identity.server: |-
    $auth:53 {
      hosts {
        $gateway $auth
        ttl 60
      }
    }
EOF
kube -n kube-system rollout restart deployment/coredns
kube -n kube-system rollout status deployment/coredns --timeout=180s
printf 'api:\n  hostAliases:\n    - ip: "%s"\n      hostnames: ["%s"]\n' "$gateway" "$auth" > gateway-values.yaml
kube create namespace onyxia --dry-run=client -o yaml | kube apply -f -
# kubectl lit les fichiers sur l’hôte. Seul le manifeste passe au cluster.
bin/helm repo add onyxia https://inseefrlab.github.io/onyxia --force-update
bin/helm repo update
python3 - <<'PYTHON' | kube apply --server-side -f -
import json
from base64 import b64encode
from pathlib import Path

assets = {
    item.name: b64encode(item.read_bytes()).decode("ascii")
    for item in Path("anstat/portal").iterdir() if item.is_file()
}
print(json.dumps({
    "apiVersion": "v1", "kind": "ConfigMap",
    "metadata": {"name": "anstat-assets-v5", "namespace": "onyxia"},
    "binaryData": assets,
}))
PYTHON
bin/helm upgrade --install onyxia onyxia/onyxia -n onyxia --version 12.1.2 \
  -f authenticated-values.yaml -f gateway-values.yaml -f anstat/anstat-values.json --wait --timeout 10m
kube -n onyxia get pods,ingress
curl -fsS --retry 12 --retry-all-errors --retry-delay 5 --max-time 10 \
  "https://$portal/api/public/healthcheck" -o /dev/null
step 'Installation terminée'
printf 'Portail  https://%s/\nConsole Keycloak  https://%s/admin/\n' "$portal" "$auth"
printf 'Compte administrateur initial  onyxia-admin\n'
printf 'Mot de passe administrateur à récupérer localement, sous root, dans %s/identity/.env (ADMIN_PASSWORD).\n' "$destination"
printf 'Créez un compte de recette dans le realm datalab, puis testez la connexion, RStudio et Jupyter.\n'
printf 'Le certificat générique nécessite une nouvelle validation DNS manuelle au renouvellement. Consultez le fichier LISEZ-MOI.md.\n'
