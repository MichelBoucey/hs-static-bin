export HS_STATIC_BIN_VER := "2.0.0"
export CURDIR := invocation_directory_native()

REPO_DIR := justfile_directory()

haskell_cabal_version := env('HASKELL_CABAL_VERSION', '')
haskell_ghc_version := env('HASKELL_GHC_VERSION', '')
haskell_git_repo_url := env('HASKELL_GIT_REPO_URL', '')
haskell_cabal_sub_project := env('HASKELL_CABAL_SUB_PROJECT', '')

help:
    @echo "Usage:"
    @echo
    @echo "   show-env-vars    Show hs-static-bin environment variables settings"
    @echo "   envrc            Create a .envrc for hs-static-bin environment variables"
    @echo "   image            Build hs-static-bin Docker image"
    @echo "   image-info       Show the hs-static-bin Docker image labels"
    @echo "   pull-image       Get pre-built hs-static-bin Docker image"
    @echo "   build            Build an Haskell static binary"
    @echo "   binary           Alias of build (deprecated)"
    @echo "   verify           Verify that built artifacts are statically linked"
    @echo "   clean            Remove target/ where Haskell binary artifacts are delivered"
    @echo "   clean-cache      Remove the hs-static-bin Cabal cache volume"
    @echo "   docker-clean     Remove hs-static-bin image and containers from Docker"
    @echo "   clean-all        Clean and docker-clean combined"
    @echo "   version          Show version"
    @echo "   help             Show this usage notice"
    @echo
    @echo "Optional env vars:"
    @echo "   HASKELL_GIT_REF        Git branch, tag or commit to build"
    @echo "   HASKELL_GIT_SHALLOW    Shallow clone when set"
    @echo "   HASKELL_CABAL_EXE      Cabal executable target to install"
    @echo "   HASKELL_CABAL_FLAGS    Extra flags passed to 'cabal configure'"
    @echo "   HASKELL_KEEP_TARGET    Keep existing target/ artifacts"
    @echo "   HASKELL_SKIP_VERIFY    Skip the static-link verification"
    @echo "   HASKELL_CABAL_CACHE    Reuse a Cabal cache volume between builds"
    @echo
    @echo "Copyright (c) 2025-2026 Michel Boucey (github.com/MichelBoucey/hs-static-bin)"

version:
    @echo ${HS_STATIC_BIN_VER}

image:
    @if [ -z "{{ haskell_ghc_version }}" ] || [ -z "{{ haskell_cabal_version }}" ]; then \
        echo "error: HASKELL_GHC_VERSION and HASKELL_CABAL_VERSION must be set" >&2; \
        exit 1; \
    fi
    docker buildx build \
    --build-arg BOOTSTRAP_HASKELL_GHC_VERSION={{ haskell_ghc_version }} \
    --build-arg BOOTSTRAP_HASKELL_CABAL_VERSION={{ haskell_cabal_version }} \
    -t hs-static-bin:ghc-{{ haskell_ghc_version }} {{ REPO_DIR }}/docker/

pull-image:
    @if [ -z "{{ haskell_ghc_version }}" ]; then \
        echo "error: HASKELL_GHC_VERSION must be set" >&2; \
        exit 1; \
    fi
    docker pull ghcr.io/michelboucey/hs-static-bin:ghc-{{ haskell_ghc_version }}
    docker image tag ghcr.io/michelboucey/hs-static-bin:ghc-{{ haskell_ghc_version }} hs-static-bin:ghc-{{ haskell_ghc_version }}

show-env-vars:
    @echo "HASKELL_CABAL_VERSION={{ haskell_cabal_version }}"
    @echo "HASKELL_GHC_VERSION={{ haskell_ghc_version }}"
    @echo "HASKELL_GIT_REPO_URL={{ haskell_git_repo_url }}"
    @echo "HASKELL_CABAL_SUB_PROJECT={{ haskell_cabal_sub_project }}"

image-info:
    @if ! docker image inspect "hs-static-bin:ghc-${HASKELL_GHC_VERSION:-}" >/dev/null 2>&1; then \
        echo "error: Docker image hs-static-bin:ghc-${HASKELL_GHC_VERSION:-} not found" >&2; \
        exit 1; \
    fi
    @labels=$(docker image inspect "hs-static-bin:ghc-${HASKELL_GHC_VERSION:-}" | \
        grep -oE '"(org\.opencontainers\.image[^"]*|hs-static-bin[^"]*)": *"[^"]*"' | \
        sed 's/: */=/; s/"//g' || true); \
    if [ -n "$labels" ]; then echo "$labels"; else echo "no labels found"; fi

binary: build

_check-build-env:
    @if [ -z "${HASKELL_GHC_VERSION:-}" ] || [ -z "${HASKELL_GIT_REPO_URL:-}" ]; then \
        echo "error: you have to set env vars HASKELL_GHC_VERSION and HASKELL_GIT_REPO_URL" >&2; \
        exit 1; \
    fi

_check-image:
    @if ! docker info >/dev/null 2>&1; then \
        echo "error: Docker daemon is not reachable" >&2; \
        exit 1; \
    fi
    @if ! docker image inspect "hs-static-bin:ghc-${HASKELL_GHC_VERSION:-}" >/dev/null 2>&1; then \
        echo "error: Docker image hs-static-bin:ghc-${HASKELL_GHC_VERSION:-} not found" >&2; \
        echo "       run 'just image' to build it or 'just pull-image' to pull it" >&2; \
        exit 1; \
    fi
    @image_cabal=$(docker image inspect "hs-static-bin:ghc-${HASKELL_GHC_VERSION:-}" 2>/dev/null | \
        grep -o '"hs-static-bin\.cabal-version": *"[^"]*"' | sed 's/.*"\([^"]*\)"$/\1/' || true); \
    if [ -n "$image_cabal" ] && [ -n "${HASKELL_CABAL_VERSION:-}" ] && [ "$image_cabal" != "$HASKELL_CABAL_VERSION" ]; then \
        echo "warning: image was built with Cabal $image_cabal, requested $HASKELL_CABAL_VERSION" >&2; \
        echo "         run 'just image' to rebuild it" >&2; \
    fi

build: _check-build-env _check-image
    @echo "hs-static-bin version ${HS_STATIC_BIN_VER}"
    @if [ -n "${HASKELL_CABAL_SUB_PROJECT:-}" ]; then \
        echo "Building Haskell static binary from ${HASKELL_GIT_REPO_URL:-} in Cabal sub-project ${HASKELL_CABAL_SUB_PROJECT}"; \
    else \
        echo "Building Haskell static binary from ${HASKELL_GIT_REPO_URL:-}"; \
    fi
    @if [ -d "{{ REPO_DIR }}/static-bin" ]; then \
        echo "warning: legacy static-bin/ found; it is no longer migrated automatically" >&2; \
    fi
    @if [ -z "${HASKELL_KEEP_TARGET:-}" ]; then \
        rm -rf "{{ CURDIR }}/target"; \
    fi
    @mkdir -p "{{ CURDIR }}/target"
    @set -eu; \
    cache_args=""; \
    if [ -n "${HASKELL_CABAL_CACHE:-}" ]; then \
        volume="hs-static-bin-cabal-ghc-${HASKELL_GHC_VERSION}"; \
        docker volume create "$volume" >/dev/null; \
        cache_args="--mount type=volume,src=$volume,dst=/root/.cabal"; \
    fi; \
    docker run --rm $cache_args \
        --env HASKELL_GIT_REPO_URL \
        --env HASKELL_GIT_REF \
        --env HASKELL_GIT_SHALLOW \
        --env HASKELL_CABAL_SUB_PROJECT \
        --env HASKELL_CABAL_EXE \
        --env HASKELL_CABAL_FLAGS \
        --env CURUID="$(id -u)" \
        --env CURGID="$(id -g)" \
        --mount type=bind,src="{{ REPO_DIR }}/script/",dst=/tmp/script/ \
        --mount type=bind,src="{{ CURDIR }}/target/",dst=/tmp/target/ \
        "hs-static-bin:ghc-${HASKELL_GHC_VERSION}" \
        /bin/ash /tmp/script/build.sh
    @if [ -z "${HASKELL_SKIP_VERIFY:-}" ]; then \
        "{{ REPO_DIR }}/script/verify-static.sh" "{{ CURDIR }}/target"; \
    fi

verify:
    @{{ REPO_DIR }}/script/verify-static.sh "{{ CURDIR }}/target"

envrc:
    @just show-env-vars | sed 's/^/export /' > .envrc

clean:
    rm -rf "{{ CURDIR }}/target/"

clean-cache:
    @if [ -z "${HASKELL_GHC_VERSION:-}" ]; then \
        echo "error: HASKELL_GHC_VERSION must be set" >&2; \
        exit 1; \
    fi
    @docker volume rm -f "hs-static-bin-cabal-ghc-${HASKELL_GHC_VERSION}" >/dev/null 2>&1 || true

docker-clean-containers:
    @if [ -z "${HASKELL_GHC_VERSION:-}" ]; then \
        echo "error: HASKELL_GHC_VERSION must be set" >&2; \
        exit 1; \
    fi
    @ids=$(docker ps -aq --filter "ancestor=hs-static-bin:ghc-${HASKELL_GHC_VERSION}" --filter status=exited); \
    if [ -n "$ids" ]; then docker rm -f $ids; fi

docker-clean: docker-clean-containers
    @if [ -z "${HASKELL_GHC_VERSION:-}" ]; then \
        echo "error: HASKELL_GHC_VERSION must be set" >&2; \
        exit 1; \
    fi
    @ids=$(docker images -q "hs-static-bin:ghc-${HASKELL_GHC_VERSION}"); \
    if [ -n "$ids" ]; then docker rmi $ids; fi

clean-all: clean docker-clean

#
# Github hs-static-bin maintenance targets
#
build-push:
    @packages/build-push

build-push-all:
    @packages/build-push-all
