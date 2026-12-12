"""Prépare les configurations à partir des modèles du pilote."""
import argparse
import json
from pathlib import Path
import re
import shutil

SITES = ("onyxia-acme", "onyxia-auth", "onyxia-portal", "onyxia-lab")
ORIGINAL_NAMES = (
    "auth.onyxia.example.com",
    "lab.onyxia.example.com",
    "onyxia.example.com",
)
HOST = re.compile(r"(?=.{1,253}$)(?:[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?\.)+[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?")


def configure(source, target, portal, auth, lab):
    names = (auth, lab, portal)
    if len(set(names)) != 3 or any(not HOST.fullmatch(name) for name in names):
        raise ValueError("Les trois noms DNS doivent être distincts et valides.")

    substitutions = dict(zip(ORIGINAL_NAMES, names))
    substitutions.update({
        old.replace(".", r"\."): new.replace(".", r"\.")
        for old, new in zip(ORIGINAL_NAMES, names)
    })
    pattern = re.compile("|".join(re.escape(key) for key in substitutions))

    def render(relative_path):
        original = (source / relative_path).read_text()
        return pattern.sub(lambda match: substitutions[match.group()], original)

    for name in ("identity", "nginx"):
        (target / name).mkdir(parents=True, exist_ok=True)
    shutil.copytree(source / "anstat", target / "anstat", dirs_exist_ok=True)
    for relative_path in (
        "authenticated-values.yaml",
        "identity/compose.yaml",
        "identity/compose.override.yaml",
        *(f"nginx/{name}" for name in SITES),
    ):
        (target / relative_path).write_text(render(relative_path))

    realm = json.loads(render("identity/datalab-realm.json"))
    realm.update(
        loginWithEmailAllowed=True,
        registrationEmailAsUsername=False,
        editUsernameAllowed=False,
        internationalizationEnabled=True,
        supportedLocales=["fr", "en"],
        defaultLocale="fr",
        loginTheme="anstat",
    )
    realm_file = target / "identity/datalab-realm.json"
    realm_file.write_text(json.dumps(realm, ensure_ascii=False, indent=2) + "\n")
    # Keycloak lit ces fichiers depuis un conteneur non privilégié.
    realm_file.chmod(0o644)
    theme = target / "anstat/identity-theme/anstat"
    theme.chmod(0o755)
    for path in theme.rglob("*"):
        path.chmod(0o755 if path.is_dir() else 0o644)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path)
    parser.add_argument("target", type=Path)
    parser.add_argument("portal")
    parser.add_argument("auth")
    parser.add_argument("lab")
    args = parser.parse_args()
    configure(args.source, args.target, args.portal, args.auth, args.lab)
