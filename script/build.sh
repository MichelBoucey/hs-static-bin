#!/bin/sh
set -eu

: "${HASKELL_GIT_REPO_URL:?HASKELL_GIT_REPO_URL must be set}"
: "${CURUID:?CURUID must be set}"
: "${CURGID:?CURGID must be set}"

HASKELL_GIT_REF=${HASKELL_GIT_REF:-}
HASKELL_GIT_SHALLOW=${HASKELL_GIT_SHALLOW:-}
HASKELL_CABAL_SUB_PROJECT=${HASKELL_CABAL_SUB_PROJECT:-}
HASKELL_CABAL_EXE=${HASKELL_CABAL_EXE:-}
HASKELL_CABAL_FLAGS=${HASKELL_CABAL_FLAGS:-}

cd /tmp
rm -rf cloned-repo

clone_repo() {
    if [ -n "$HASKELL_GIT_SHALLOW" ]; then
        git clone --depth 1 "$@" cloned-repo
    else
        git clone "$@" cloned-repo
    fi
}

if [ -n "$HASKELL_GIT_REF" ]; then
    echo "Cloning $HASKELL_GIT_REPO_URL at ref $HASKELL_GIT_REF"
    if [ -n "$HASKELL_GIT_SHALLOW" ] &&
       git clone --depth 1 --branch "$HASKELL_GIT_REF" "$HASKELL_GIT_REPO_URL" cloned-repo; then
        :
    else
        # The ref may be a commit hash, which --branch does not accept.
        rm -rf cloned-repo
        clone_repo "$HASKELL_GIT_REPO_URL"
        git -C cloned-repo checkout --detach "$HASKELL_GIT_REF"
    fi
else
    echo "Cloning $HASKELL_GIT_REPO_URL"
    clone_repo "$HASKELL_GIT_REPO_URL"
fi

project_dir="cloned-repo/$HASKELL_CABAL_SUB_PROJECT"
cd "$project_dir"

if ! { [ -f cabal.project ] || [ -n "$(find . -maxdepth 1 -name '*.cabal' -print -quit)" ] || [ -f ../cabal.project ]; }; then
    echo "error: no cabal.project or .cabal file found in $project_dir" >&2
    exit 1
fi

cabal update

# cabal configure persists these options in cabal.project.local for the
# subsequent install command.
# shellcheck disable=SC2086
cabal configure --ghc-option=-O2 \
                --ghc-option=-split-sections \
                --ghc-option=-fPIC \
                $HASKELL_CABAL_FLAGS

install_targets=$HASKELL_CABAL_EXE

# shellcheck disable=SC2086
cabal --enable-executable-static \
      --disable-documentation \
      --overwrite-policy=always \
      --install-method=copy \
      --installdir=/tmp/target \
      install $install_targets

first_artifact=$(find /tmp/target -maxdepth 1 -type f -print -quit)
if [ -z "$first_artifact" ]; then
    echo "error: cabal install produced no artifact in /tmp/target" >&2
    exit 1
fi

echo "Installed artifacts:"
find /tmp/target -maxdepth 1 -type f -print

command -v strip >/dev/null 2>&1 || {
    echo "error: strip not found" >&2
    exit 1
}

find /tmp/target -maxdepth 1 -type f -exec strip --strip-all {} +

# Set the right ownership
find /tmp/target -maxdepth 1 -type f -exec chown "$CURUID:$CURGID" {} +
