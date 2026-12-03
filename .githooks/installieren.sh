#!/bin/sh
# Repo-Hooks aktivieren: legt in .git/hooks je Hook einen kleinen Aufrufer an,
# der die versionierte Fassung unter .githooks/ ausführt. Änderungen an den
# Hooks wirken damit ohne erneutes Installieren. Einmal je Arbeitskopie:
#
#     sh .githooks/installieren.sh
#
# pre-commit: AZITC-Toolkit/VERSION hochzählen.
set -e
ziel="$(git rev-parse --git-common-dir)/hooks"
mkdir -p "$ziel"
for hook in pre-commit; do
    printf '#!/bin/sh\nexec "$(git rev-parse --show-toplevel)/.githooks/%s" "$@"\n' "$hook" > "$ziel/$hook"
    chmod +x "$ziel/$hook"
    echo "installiert: $ziel/$hook -> .githooks/$hook"
done
