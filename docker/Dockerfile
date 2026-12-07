FROM alpine:3.25

ARG BOOTSTRAP_HASKELL_GHC_VERSION
ARG BOOTSTRAP_HASKELL_CABAL_VERSION

LABEL org.opencontainers.image.title="hs-static-bin" \
      org.opencontainers.image.description="Build static Haskell binaries in a Docker container" \
      org.opencontainers.image.source="https://github.com/MichelBoucey/hs-static-bin" \
      org.opencontainers.image.licenses="BSD-3-Clause" \
      hs-static-bin.ghc-version="${BOOTSTRAP_HASKELL_GHC_VERSION}" \
      hs-static-bin.cabal-version="${BOOTSTRAP_HASKELL_CABAL_VERSION}"

ENV PATH="/root/.ghcup/bin:$PATH" \
    BOOTSTRAP_HASKELL_NONINTERACTIVE=1 \
    BOOTSTRAP_HASKELL_INSTALL_NO_STACK=1 \
    BOOTSTRAP_HASKELL_GHC_VERSION=$BOOTSTRAP_HASKELL_GHC_VERSION \
    BOOTSTRAP_HASKELL_CABAL_VERSION=$BOOTSTRAP_HASKELL_CABAL_VERSION

RUN apk --no-cache add binutils binutils-gold curl gcc g++ git gmp-dev ncurses-dev ncurses-static \
    libffi-dev make xz tar perl zlib-dev zlib-static sudo libc6-compat gmp-static \
    && curl --proto '=https' --tlsv1.2 -sSf https://get-ghcup.haskell.org | sh

CMD ["mkdir","/tmp/script/"]
