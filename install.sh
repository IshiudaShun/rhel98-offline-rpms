#!/bin/bash
# Offline install of the bundled RPMs from the local repo next to this script.
set -euo pipefail
cd "$(dirname "$0")"
PKGS=(podman jq bind-utils httpd-tools cloud-utils-growpart)
dnf install -y --disablerepo='*' \
  --repofrompath=offline,"file://$PWD/rpms" --enablerepo=offline \
  --setopt=offline.gpgcheck=1 \
  --setopt=offline.gpgkey=file:///etc/pki/rpm-gpg/RPM-GPG-KEY-redhat-release "${PKGS[@]}"
rpm -q "${PKGS[@]}"
