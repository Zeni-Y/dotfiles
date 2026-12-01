# ─────────────────────────────────────────────────────────
# dotfiles のテスト環境 (素の Ubuntu 24.04、sudo の無いユーザー)
#
# **root の無い共有サーバーを再現する箱。** ユーザーは sudo グループに入れず、
# apt で入っているのは共有サーバーに大抵あるもの (git / curl / perl / python3) だけ。
# この中で ./install.sh を走らせ、L1〜L3 だけでどこまで再現できるかを確かめる。
#
# 推奨の起動方法は docker/debug/run.sh。リポジトリをマウントし、
# ホストの GITHUB_TOKEN を渡した状態で対話シェルに入れる。
# ─────────────────────────────────────────────────────────
FROM ubuntu:24.04

ENV DEBIAN_FRONTEND=noninteractive \
    LANG=en_US.UTF-8

RUN apt-get update && \
    apt-get install -y --no-install-recommends \
      curl \
      xz-utils \
      git \
      ca-certificates \
      perl \
      python3 \
      locales && \
    locale-gen en_US.UTF-8 && \
    rm -rf /var/lib/apt/lists/*

ARG USERNAME=zenimoto
# ホスト側のリポジトリディレクトリ所有者と UID/GID を揃えないと
# git が "repository ... is not owned by current user" で弾くため、
# ビルド時にホストの id -u / id -g を渡す。
ARG USER_UID=1000
ARG USER_GID=${USER_UID}

# Ubuntu 24.04 の base image には UID/GID 1000 の `ubuntu` ユーザが
# 標準で居る。ホスト UID と衝突するので先に消してから作り直す。
# 高 UID (sandbox 等) で useradd するとログ初期化に時間が掛かるので
# --no-log-init を付ける。sudoers には入れない (共有サーバーの再現)。
RUN userdel -r ubuntu 2>/dev/null || true && \
    groupadd --gid "${USER_GID}" "${USERNAME}" && \
    useradd --no-log-init --uid "${USER_UID}" --gid "${USER_GID}" \
            -m -s /bin/bash "${USERNAME}"

# Docker の `USER` 命令は実行 UID を切り替えるだけで環境変数 $USER までは
# 設定しない。
ENV USER=${USERNAME} \
    HOME=/home/${USERNAME}

USER ${USERNAME}
WORKDIR /home/${USERNAME}/dotfiles

CMD ["/bin/bash", "--login"]
