# syntax=docker/dockerfile:1
# ─────────────────────────────────────────────────────────────
# working (Ubuntu ベース) 開発コンテナ
#
# 手元のマシンと同じ 2 段構えをそのままイメージにする:
#   1. root で L0 (packages/apt.txt) と sshd を apt で入れる
#   2. 一般ユーザーに降りて ./install.sh (L1〜L3: mise・symlink・生成物)
# コンテナを起動した時点で fish / neovim / claude などが揃っている。
#
# Nix 時代にあった nix-daemon の上げ下げ (ビルド時と起動時の 2 回) は要らない。
# mise は ~/.local/share/mise に書くだけで、常駐プロセスを持たない。
#
# ビルドコンテキストは **リポジトリルート**。Makefile が `-f` 付きで
# `../..` を渡すので、`make build` を使う限り意識しなくてよい。
# ─────────────────────────────────────────────────────────────
FROM ubuntu:24.04

ARG USERNAME=user
ARG USER_UID=1000
ARG USER_GID=$USER_UID
# 起動時に https://github.com/${GITHUB_USER}.keys から authorized_keys を取得する
ARG GITHUB_USER=Zeni-Y
# 0 にすると ./install.sh を飛ばす。Dockerfile 自体をいじっていて
# ビルドを数分で回したいとき用。
ARG INSTALL_DOTFILES=1

ENV TZ=Asia/Tokyo
ENV DEBIAN_FRONTEND=noninteractive
# entrypoint.sh から参照するため、ビルド時の値をランタイム環境変数にも残す
ENV USERNAME=${USERNAME}
ENV GITHUB_USER=${GITHUB_USER}

RUN ln -snf /usr/share/zoneinfo/$TZ /etc/localtime && echo $TZ > /etc/timezone

# ─── L0: root が要るもの ─────────────────────────────────────
# 一覧は手元のマシンと同じ packages/apt.txt。コンテナ固有なのは sudo と sshd だけ。
COPY packages/apt.txt /tmp/apt.txt
RUN apt-get update && \
    sed -e 's/#.*//' /tmp/apt.txt | xargs apt-get install -y --no-install-recommends \
        sudo openssh-server && \
    apt-get clean && \
    rm -rf /var/lib/apt/lists/* /tmp/apt.txt && \
    locale-gen ja_JP.UTF-8 en_US.UTF-8 && \
    # SSH サーバー設定（公開鍵認証のみ、agent forwarding 有効）
    mkdir -p /var/run/sshd && \
    sed -ri 's/^#?PasswordAuthentication\s+.*/PasswordAuthentication no/' /etc/ssh/sshd_config && \
    sed -ri 's/^#?PubkeyAuthentication\s+.*/PubkeyAuthentication yes/' /etc/ssh/sshd_config && \
    sed -ri 's/^#?AllowAgentForwarding\s+.*/AllowAgentForwarding yes/' /etc/ssh/sshd_config && \
    # `ssh <host> <command>` (非対話) では ~/.bashrc の末尾まで届かず、
    # sshd 既定の PATH には ~/.local/bin (mise のツールへの symlink) が入っていない。
    printf 'SetEnv PATH=/home/%s/.local/bin:/usr/local/bin:/usr/bin:/bin\n' \
        "${USERNAME}" >> /etc/ssh/sshd_config

# ユーザー作成。ubuntu:24.04 には UID 1000 の ubuntu ユーザーが居て、
# ホストの UID と衝突するので先に消す。
RUN userdel -r ubuntu 2>/dev/null || true && \
    groupadd --gid $USER_GID $USERNAME && \
    useradd --no-log-init --uid $USER_UID --gid $USER_GID -m $USERNAME -G sudo -s /bin/bash && \
    echo '%sudo ALL=(ALL) NOPASSWD:ALL' >> /etc/sudoers

# ─── L1〜L3: ./install.sh ────────────────────────────────────
# GITHUB_TOKEN は build secret で渡す (Makefile が環境変数から渡す)。
# mise は版の解決に GitHub API を叩き、未認証だと 1 時間 60 回で足りなくなることがある。
# secret はイメージの層には残らない。
COPY --chown=${USER_UID}:${USER_GID} . /home/${USERNAME}/dotfiles
USER ${USERNAME}
WORKDIR /home/${USERNAME}
RUN --mount=type=secret,id=github_token,uid=${USER_UID} \
    if [ "${INSTALL_DOTFILES}" = "1" ]; then \
        if [ -r /run/secrets/github_token ]; then export GITHUB_TOKEN="$(cat /run/secrets/github_token)"; fi; \
        USER=${USERNAME} HOME=/home/${USERNAME} ./dotfiles/install.sh; \
    else \
        echo "==> INSTALL_DOTFILES=${INSTALL_DOTFILES}: ./install.sh を飛ばした"; \
    fi

# sshd を PID 1 として foreground 実行する (root 権限が必須)。
# SSH ログイン後は鍵に対応するユーザーに切り替わる。
# `docker exec` で入る場合は `-u $USERNAME` を指定する。
USER root
COPY docker/working/entrypoint.sh /usr/local/bin/entrypoint.sh
RUN chmod +x /usr/local/bin/entrypoint.sh
ENTRYPOINT ["/usr/local/bin/entrypoint.sh"]
