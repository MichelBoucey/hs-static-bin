#!/bin/ash

cd /tmp

echo "Cloning $HASKELL_GIT_REPO_URL"
git clone $HASKELL_GIT_REPO_URL cloned-repo

cd cloned-repo/$HASKELL_CABAL_SUB_PROJECT

cabal update

cabal configure --ghc-option=-O2 \
                --ghc-option=-split-sections \
                --ghc-option=-fPIC

cabal --enable-executable-static \
      --disable-documentation \
      --overwrite-policy=always \
      --install-method=copy \
      --installdir=/tmp/target \
      install

# Set the right ownership
chown $CURUID:$CURGID /tmp/target/*
