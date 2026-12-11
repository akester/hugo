variable "version" {
  type    = string
}

variable "hugo_version" {
  type    = string
}

variable "sass_version" {
  type    = string
  default = "1.109.0"
}

source "docker" "debian-amd64" {
  commit = true
  image  = "debian:13"
  changes = [
    "ENTRYPOINT [\"\"]",
    "WORKDIR [\"/tmp\"]"
  ]
}

source "docker" "debian-arm64" {
  commit = true
  image  = "arm64v8/debian:13"
  changes = [
    "ENTRYPOINT [\"\"]",
    "WORKDIR [\"/tmp\"]"
  ]
}

build {
sources = [
    "source.docker.debian-amd64",
    "source.docker.debian-arm64"
  ]

  # Use the local apt cache (amd64 only), removed at the end of the build
  provisioner "shell" {
    only = ["docker.debian-amd64"]
    inline = [
      "set -e",
      "set -x",
      "cp /etc/apt/sources.list.d/debian.sources /root/debian.sources.orig",
      "sed -i 's#http://deb.debian.org/#http://apt.kester.cloud/#' /etc/apt/sources.list.d/debian.sources",
    ]
    inline_shebang = "/bin/bash -e"
  }

  provisioner "shell" {
    environment_vars = [
      "DEBIAN_FRONTEND=noninteractive",
      "DEBIAN_PRIORITY=critical"
    ]
    inline = [
      "set -e",
      "set -x",
      "apt-get update",
      "apt-get -y dist-upgrade",
    ]
    inline_shebang = "/bin/bash -e"
  }

  provisioner "shell" {
    environment_vars = [
      "DEBIAN_FRONTEND=noninteractive",
      "DEBIAN_PRIORITY=critical"
    ]
    inline = [
      "set -e",
      "set -x",
      "apt-get -y install wget golang",
  ]
    inline_shebang = "/bin/bash -e"
  }

  # Download the correct exec for our arch
  provisioner "shell" {
    inline = [
      "wget -nv -O /tmp/hugo.tar.gz  https://github.com/gohugoio/hugo/releases/download/v${var.hugo_version}/hugo_extended_${var.hugo_version}_linux-amd64.tar.gz",
    ]
    inline_shebang = "/bin/bash -e"
    only = ["docker.debian-amd64"]

  }
  provisioner "shell" {
    inline = [
      "wget -nv -O /tmp/hugo.tar.gz  https://github.com/gohugoio/hugo/releases/download/v${var.hugo_version}/hugo_extended_${var.hugo_version}_linux-arm64.tar.gz",
    ]
    inline_shebang = "/bin/bash -e"
    only = ["docker.debian-arm64"]
  }

  provisioner "shell" {
    environment_vars = [
      "DEBIAN_FRONTEND=noninteractive",
      "DEBIAN_PRIORITY=critical"
    ]
    inline = [
      "cd /tmp && tar -xzvf hugo.tar.gz",
      "mv /tmp/hugo /usr/bin/hugo",
      "chmod 0755 /usr/bin/hugo",
      "rm /tmp/hugo.tar.gz",
    ]
    inline_shebang = "/bin/bash -e"
  }

  # Dart Sass (Hugo no longer bundles a SCSS transpiler that works with modern themes)
  provisioner "shell" {
    inline = [
      "set -e",
      "wget -nv -O /tmp/sass.tar.gz https://github.com/sass/dart-sass/releases/download/${var.sass_version}/dart-sass-${var.sass_version}-linux-x64.tar.gz",
      "mkdir -p /opt && tar -C /opt -xzf /tmp/sass.tar.gz",
      "ln -sf /opt/dart-sass/sass /usr/local/bin/sass",
      "rm /tmp/sass.tar.gz",
    ]
    inline_shebang = "/bin/bash -e"
    only = ["docker.debian-amd64"]
  }
  provisioner "shell" {
    inline = [
      "set -e",
      "wget -nv -O /tmp/sass.tar.gz https://github.com/sass/dart-sass/releases/download/${var.sass_version}/dart-sass-${var.sass_version}-linux-arm64.tar.gz",
      "mkdir -p /opt && tar -C /opt -xzf /tmp/sass.tar.gz",
      "ln -sf /opt/dart-sass/sass /usr/local/bin/sass",
      "rm /tmp/sass.tar.gz",
    ]
    inline_shebang = "/bin/bash -e"
    only = ["docker.debian-arm64"]
  }

  provisioner "shell" {
    environment_vars = [
      "DEBIAN_FRONTEND=noninteractive",
      "DEBIAN_PRIORITY=critical"
    ]
    inline = [
      "set -e",
      "set -x",
      "rm -f /etc/apt/apt.conf.d/01proxy",
      "apt update",
      "apt autoremove",
      "apt clean",
    ]
    inline_shebang = "/bin/bash -e"
  }

  # Remove the local apt cache
  provisioner "shell" {
    only = ["docker.debian-amd64"]
    inline = [
      "set -e",
      "set -x",
      "mv /root/debian.sources.orig /etc/apt/sources.list.d/debian.sources",
      "rm -rf /var/lib/apt/lists/*",
    ]
    inline_shebang = "/bin/bash -e"
  }

  post-processor "docker-tag" {
    repository = "akester/hugo"
    tags = [
      "${source.name}-${var.version}",
    ]
  }
}

packer {
  required_plugins {
    docker = {
      version = ">= 0.0.7"
      source  = "github.com/hashicorp/docker"
    }
  }
}
