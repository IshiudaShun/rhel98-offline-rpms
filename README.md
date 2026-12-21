# rhel98-offline-rpms

RHEL 9.8 (x86_64) 用に、次の5パッケージを依存関係込みで取得し、オフライン(閉域)環境へ持ち込んでインストールできるよう1つの tar.gz に固めたもの。

- podman
- jq
- bind-utils
- httpd-tools
- cloud-utils-growpart

## 成果物

リポジトリの `dist/` に tar.gz をそのままコミットしている。同じファイルは GitHub Release `v20261221` の asset にもある。

- `rhel98-offline-rpms-x86_64.tar.gz` (約 79 MB、RPM 154個 + repodata + install.sh)
- `rhel98-offline-rpms-x86_64.tar.gz.sha256`

取得例(インターネット側の端末で):

```bash
# 方法1: リポジトリごと clone
git clone https://github.com/IshiudaShun/rhel98-offline-rpms.git
cd rhel98-offline-rpms/dist
sha256sum -c rhel98-offline-rpms-x86_64.tar.gz.sha256

# 方法2: tar.gz だけ取る
curl -LO https://github.com/IshiudaShun/rhel98-offline-rpms/raw/main/dist/rhel98-offline-rpms-x86_64.tar.gz
curl -LO https://github.com/IshiudaShun/rhel98-offline-rpms/raw/main/dist/rhel98-offline-rpms-x86_64.tar.gz.sha256
sha256sum -c rhel98-offline-rpms-x86_64.tar.gz.sha256
```

tar.gz の中身:

```
rhel98-offline-rpms/
├── install.sh   # オフラインインストール用スクリプト
└── rpms/        # RPM 154個 + repodata/(createrepo_c 済みのローカルリポジトリ)
```

## インストール手順(閉域側の RHEL 9.8)

root で実行する。インターネット接続・サブスクリプションは不要。

```bash
tar xzf rhel98-offline-rpms-x86_64.tar.gz
./rhel98-offline-rpms/install.sh
```

install.sh がやっていること(手で打つ場合はこれと同じ):

```bash
cd rhel98-offline-rpms
dnf install -y --disablerepo='*' \
  --repofrompath=offline,"file://$PWD/rpms" --enablerepo=offline \
  --setopt=offline.gpgcheck=1 \
  --setopt=offline.gpgkey=file:///etc/pki/rpm-gpg/RPM-GPG-KEY-redhat-release \
  podman jq bind-utils httpd-tools cloud-utils-growpart
```

- 既存リポジトリはすべて無効化し、同梱のローカルリポジトリだけを使う。
- 既に入っているパッケージは入れ直さず、足りない依存だけが入る。
- GPG 署名検証は有効。鍵は RHEL 標準の `/etc/pki/rpm-gpg/RPM-GPG-KEY-redhat-release` を使う。

### やってはいけない入れ方

`dnf install ./rpms/*.rpm` のように RPM ファイルを全部直接指定しない。同梱物は「空のシステム」を前提にした依存の全量なので、既存環境の `coreutils-single` と同梱の `coreutils` が衝突して失敗する(ubi9:9.8 で実際に失敗を確認済み)。必ず上記のローカルリポジトリ経由で、パッケージ名を指定して入れる。

## 収録バージョン

| パッケージ | バージョン |
|---|---|
| podman | 5.8.2-8.el9_8 |
| jq | 1.6-19.el9_8.2 |
| bind-utils | 9.16.23-40.el9_8.13 |
| httpd-tools | 2.4.62-13.el9_8.9 |
| cloud-utils-growpart | 0.33-1.el9 |

全 RPM が `el9` / `el9_8` で、`el9_9` は含まない。

## 前提と制約

- 対象は RHEL 9.8 x86_64。他のマイナーリリースでは未検証。古い 9.x に入れると、同梱の 9.8 版で既存パッケージ(glibc 等)が更新される場合がある。逆に、閉域側が同梱物より新しいエラータ適用済みで、同梱の依存の方が古い場合は依存解決に失敗しうる。
- weak dependency(Recommends)は含まない(`install_weak_deps=False` で取得)。podman の基本動作には不要。
- Red Hat のサブスクリプション経由で取得したバイナリ(`redhat-release` を含む)を同梱している。リポジトリはユーザー判断で public にしている(2026-12-21)。

## 作り方(再作成・パッケージ追加する場合)

サブスクリプション登録済みの RHEL 9 ホストで実行した手順。

### 1. 9.8 に固定して依存の全量をダウンロード

```bash
mkdir -p work/root rpms
dnf install -y --downloadonly \
  --disableplugin=subscription-manager,product-id \
  --installroot=$PWD/work/root \
  --releasever=9.8 \
  --setopt=reposdir=/etc/yum.repos.d \
  --setopt=install_weak_deps=False \
  --nogpgcheck \
  --downloaddir=$PWD/rpms \
  podman jq bind-utils httpd-tools cloud-utils-growpart \
  container-selinux passt-selinux glibc-gconv-extra
```

ポイント:

- `--installroot` に空ディレクトリを指定する。ホストに既に入っているパッケージも含め、依存を全部取得するため。`dnf download --resolve` はホストに入っている依存を落とさないので使わない。
- `--releasever=9.8` が必須。`9` のままだと CDN の最新ストリーム(作成時点で 9.9)から取得され、`el9_9` のパッケージが混ざる。`9.8` 指定時の取得元は `https://cdn.redhat.com/content/dist/rhel9/9.8/x86_64/{baseos,appstream}/os/`。
- `--disableplugin=subscription-manager,product-id` を付ける。作成ホストでは `dnf makecache --timer` が subscription-manager 処理で固まっており、プラグイン有効だと dnf が無応答になった。リポジトリ定義とエンタイトルメント証明書はホストの `/etc/yum.repos.d/redhat.repo` から読むので、プラグインなしでも取得できる。
- `--nogpgcheck` は空の installroot に GPG 鍵がないため。署名検証はインストール時に行う。
- **条件付き依存(rich dependency)は空の installroot では取得されない。** 例えば podman は `(container-selinux if selinux-policy)` を要求するが、空の installroot には selinux-policy がないので container-selinux は落ちてこない。一方、実機の RHEL には selinux-policy が入っているため、閉域でのインストール時に container-selinux が足りなくなる(初版の RPM 132個版で実際に指摘された)。そのため、条件付き依存の対象を明示的にダウンロード対象へ加えている。

  | 要求元 | 条件付き依存 | 明示追加したもの |
  |---|---|---|
  | podman / containers-common | `container-selinux if selinux-policy` | container-selinux |
  | passt | `passt-selinux if selinux-policy-targeted` | passt-selinux |
  | glibc | `glibc-gconv-extra if redhat-rpm-config` | glibc-gconv-extra |

  パッケージを追加したら、取得後に次のコマンドで条件付き依存を洗い出し、条件の対象が実機に入りうるものなら同様に追加する:

  ```bash
  for f in rpms/*.rpm; do rpm -qp --requires "$f" 2>/dev/null | grep -E ' if | unless ' | sed "s|^|$(basename "$f"): |"; done
  ```

### 2. repodata を作る

createrepo_c をホストに入れずに済むよう、UBI コンテナ内で実行した。

```bash
podman run --rm -v $PWD/rpms:/rpms:Z registry.access.redhat.com/ubi9/ubi:9.8 \
  bash -c 'dnf install -y -q createrepo_c && createrepo_c /rpms'
```

### 3. 固めて検証

```bash
mkdir -p dist/rhel98-offline-rpms
cp -a rpms install.sh dist/rhel98-offline-rpms/
tar -C dist -czf dist/rhel98-offline-rpms-x86_64.tar.gz rhel98-offline-rpms
rm -rf dist/rhel98-offline-rpms
(cd dist && sha256sum rhel98-offline-rpms-x86_64.tar.gz > rhel98-offline-rpms-x86_64.tar.gz.sha256)

# ネットワークなしの RHEL 9.8 コンテナで、展開→install.sh が通ることを確認
podman run --rm --network=none -v $PWD/dist:/dist:ro,Z registry.access.redhat.com/ubi9/ubi:9.8 bash -c '
  cd /tmp && tar xzf /dist/rhel98-offline-rpms-x86_64.tar.gz &&
  ./rhel98-offline-rpms/install.sh &&
  podman --version && jq --version && dig -v && htpasswd -nbB u p && growpart --help | head -1'
```

パッケージを追加する場合は、手順1のパッケージ名と install.sh の `PKGS` の両方に追記する。

### 4. Release に上げる

```bash
gh release create v<日付> -R IshiudaShun/rhel98-offline-rpms \
  dist/rhel98-offline-rpms-x86_64.tar.gz dist/rhel98-offline-rpms-x86_64.tar.gz.sha256
```

tar.gz は `dist/` にもコミットする(`.gitignore` で `dist/` を除外しているので `git add -f` が必要)。GitHub は 1 ファイル 100 MB を超えると push を拒否する。パッケージ追加で 100 MB を超えたら、git には入れず Release asset だけにする。古い tar.gz は履歴に残り続けるので、更新のたびにリポジトリが重くなる点にも注意。

```bash
git add -f dist/rhel98-offline-rpms-x86_64.tar.gz dist/rhel98-offline-rpms-x86_64.tar.gz.sha256
git commit -m "Update bundle" && git push
```

## 検証結果(2026-12-21)

`registry.access.redhat.com/ubi9/ubi:9.8` で tar.gz の展開と install.sh を実行した。install.sh は同梱リポジトリ以外をすべて無効化する。

- A: selinux-policy なし・`--network=none`。38 パッケージが新規インストールされ、GPG 署名検証も通過した。
- B: 先に selinux-policy-targeted を入れた状態(実機 RHEL 相当)。40 パッケージが入り、container-selinux と passt-selinux も同梱リポジトリから入った。
- `podman --version`(5.8.2)、`jq --version`(1.6)、`dig -v`(9.16.23-RH)、`htpasswd -nbB`、`growpart --help` がすべて動作した。
- 実機(VM)の RHEL 9.8 minimal インストール環境では未検証。
