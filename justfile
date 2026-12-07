export HS_STATIC_BIN_VER := "1.3.1"
export CURDIR := invocation_directory_native()

haskell_cabal_version :=env('HASKELL_CABAL_VERSION','')
haskell_ghc_version := env('HASKELL_GHC_VERSION','')
haskell_git_repo_url := env('HASKELL_GIT_REPO_URL','')
haskell_cabal_sub_project := env('HASKELL_CABAL_SUB_PROJECT','')

help:
    @echo "Usage:"
    @echo
    @echo "   show-env-vars    Show hs-static-bin environment variables settings"
    @echo "   envrc            Create a .envrc for hs-static-bin environment variables"
    @echo "   image            Build hs-static-bin Docker image"
    @echo "   pull-image       Get pre-built hs-static-bin Docker image"
    @echo "   build            Build an Haskell static binary"
    @echo "   binary           Alias of build (deprecated)"
    @echo "   clean            Remove target/ where Haskell binary artifacts are delivered"
    @echo "   docker-clean     Remove hs-static-bin image and containers from Docker"
    @echo "   clean-all        Clean and docker-clean combined"
    @echo "   version          Show version"
    @echo "   help             Show this usage notice"
    @echo
    @echo "Copyright (c) 2025-2026 Michel Boucey (github.com/MichelBoucey/hs-static-bin)"

version:
    @echo ${HS_STATIC_BIN_VER}

image:
    docker buildx build \
    --build-arg BOOTSTRAP_HASKELL_GHC_VERSION={{haskell_ghc_version}} \
    --build-arg BOOTSTRAP_HASKELL_CABAL_VERSION={{haskell_cabal_version}} \
    -t hs-static-bin:ghc-{{haskell_ghc_version}} docker/

pull-image:
    docker pull ghcr.io/michelboucey/hs-static-bin:ghc-{{haskell_ghc_version}}
    docker image tag ghcr.io/michelboucey/hs-static-bin:ghc-{{haskell_ghc_version}} hs-static-bin:ghc-{{haskell_ghc_version}}

show-env-vars:
    @echo "HASKELL_CABAL_VERSION={{haskell_cabal_version}}"
    @echo "HASKELL_GHC_VERSION={{haskell_ghc_version}}"
    @echo "HASKELL_GIT_REPO_URL={{haskell_git_repo_url}}"
    @echo "HASKELL_CABAL_SUB_PROJECT={{haskell_cabal_sub_project}}"

binary: build

build:
    @echo "hs-static-bin version ${HS_STATIC_BIN_VER}"
    @if [ -n "$$HASKELL_GHC_VERSION" ] && [ -n "$$HASKELL_GIT_REPO_URL" ]; then \
        echo -n "Building Haskell static binary artifact at {{haskell_git_repo_url}}"; \
              if [ -n "$$HASKELL_CABAL_SUB_PROJECT" ]; then \
                 echo " in Cabal sub-project {{haskell_cabal_sub_project}}"; \
              else \
                 echo; \
              fi \
    else \
        echo "You have to set env vars HASKELL_GHC_VERSION and HASKELL_GIT_REPO_URL"; \
        exit 1; \
    fi
    @if [ -d "static-bin" ]; then \
        echo "Moving static-bin/ to target/ for compatibility"; \
        mv ${CURDIR}/static-bin ${CURDIR}/target; \
    fi
    @if [ ! -d "target" ]; then \
        mkdir ${CURDIR}/target; \
    fi
    @docker run \
    --env HASKELL_GIT_REPO_URL \
    --env HASKELL_CABAL_SUB_PROJECT \
    --env CURUID=$(id -u) \
    --env CURGID=$(id -g) \
    --mount type=bind,src=${CURDIR}/script/,dst=/tmp/script/ \
    --mount type=bind,src=${CURDIR}/target/,dst=/tmp/target/ \
    hs-static-bin:ghc-${HASKELL_GHC_VERSION} \
    /bin/ash /tmp/script/build.sh
    strip --strip-all ${CURDIR}/target/*
    just docker-clean-containers

envrc:
    @just show-env-vars | sed 's/^/export /' > .envrc

clean:
    rm -rf ${CURDIR}/target/

docker-clean-containers:
    @echo $(docker ps -a -q -f ancestor=hs-static-bin:ghc-{{haskell_ghc_version}} -f status=exited) | xargs -r docker rm -f

docker-clean: docker-clean-containers
    @echo $(docker images | grep -P hs-static-bin\\s*ghc-{{haskell_ghc_version}} | awk '{print $$3}' | uniq) | xargs -r docker rmi

clean-all: clean docker-clean

#
# Github hs-static-bin maintenance targets
# 
build-push:
    @packages/build-push

build-push-all:
    @packages/build-push-all
