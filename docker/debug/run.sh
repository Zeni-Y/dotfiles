#!/usr/bin/env bash
# dotfiles のテスト用 Ubuntu コンテナ (sudo の無いユーザー) を起動する。
#
#   - リポジトリルートを ~/dotfiles にマウントする
#   - ホストの GITHUB_TOKEN をコンテナに渡す (mise の API 回数制限対策)
#   - 追加引数はそのままコンテナのコマンドに渡される
#   - --rm なので、抜ければ ~/ に入れたものはすべて消える
#
# 使い方:
#   docker/debug/run.sh                       # 対話シェル
#   docker/debug/run.sh ./install.sh          # 共有サーバー相当の環境で一通り入れる
set -euo pipefail

# このスクリプトは docker/debug/ にあるので 2 階層上がリポジトリルート
REPO_ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
USERNAME="${USERNAME:-zenimoto}"
HOST_UID="$(id -u)"
HOST_GID="$(id -g)"
# UID/GID をタグに混ぜて、ホストごと/ユーザごとに別イメージにする。
IMAGE="${IMAGE:-dotfiles-test:${HOST_UID}-${HOST_GID}}"

if ! docker image inspect "${IMAGE}" >/dev/null 2>&1; then
    echo "==> イメージ ${IMAGE} が見つからないのでビルドします"
    docker build \
        --build-arg "USERNAME=${USERNAME}" \
        --build-arg "USER_UID=${HOST_UID}" \
        --build-arg "USER_GID=${HOST_GID}" \
        -f "${REPO_ROOT}/docker/debug/Dockerfile" -t "${IMAGE}" "${REPO_ROOT}/docker/debug"
fi

exec docker run --rm -it --init \
    -v "${REPO_ROOT}:/home/${USERNAME}/dotfiles" \
    -e GITHUB_TOKEN="${GITHUB_TOKEN:-}" \
    "${IMAGE}" "$@"
