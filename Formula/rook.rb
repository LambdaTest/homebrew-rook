# typed: false
# frozen_string_literal: true

require "json"

class Rook < Formula
  desc "Agent assurance from the terminal"
  homepage "https://github.com/LambdaTest/rook"
  # update-formula.yml rewrites this line and every url/sha256 pair below.
  # `brew audit` reports it as redundant with the version in the URLs. It stays:
  # the release pipeline and brew-smoke read the formula's version from it.
  version "0.2.4"
  # Proprietary: governed by the TestMu AI Terms of Service
  # https://www.testmuai.com/legal/terms-of-service/
  license :cannot_represent

  # The release's own tarballs, one per platform. Each holds rook's executable
  # and the files it reads, so nothing is built or fetched at install time.
  on_macos do
    on_arm do
      url "https://github.com/LambdaTest/rook/releases/download/v0.2.4/rook-0.2.4-darwin-arm64.tar.gz"
      sha256 "ea57cbaf4a0e5b4ffa13e67aa0a5221d35dbabec199873fcdffcd66698d7c732"
    end
    on_intel do
      url "https://github.com/LambdaTest/rook/releases/download/v0.2.4/rook-0.2.4-darwin-x64.tar.gz"
      sha256 "33286badf6f2512b1d65ecc5887b209400232fb53aae6fba5f49cccca9fc31a1"
    end
  end

  on_linux do
    on_arm do
      url "https://github.com/LambdaTest/rook/releases/download/v0.2.4/rook-0.2.4-linux-arm64.tar.gz"
      sha256 "d86391b2a7f4071d089b0c414f1283ba0d3b8db3712dfae43a4f9fbce15b1df7"
    end
    on_intel do
      url "https://github.com/LambdaTest/rook/releases/download/v0.2.4/rook-0.2.4-linux-x64.tar.gz"
      sha256 "b0f0de61fab1f36086171eaa5b903d57cc3587606514175706d2b9cf989f2b24"
    end
  end

  def install
    os = OS.mac? ? "darwin" : "linux"
    arch = Hardware::CPU.arm? ? "arm64" : "x64"
    tag = "#{os}-#{arch}"

    # The keg is laid out as an npm global install of @testmuai/rook, as every
    # earlier version of this formula laid it out. `rook update` recognises a
    # Homebrew install by this exact path, and after `brew upgrade` the rook
    # that ran it (the previous version) reads the new keg at the same path to
    # confirm the new version.
    pkg = libexec/"lib/node_modules/@testmuai/rook"
    main = Dir["lib/node_modules/*/rook"]
    odie "expected one main package in the tarball, found #{main.size}" if main.size != 1
    pkg.install Dir["#{main.first}/*"]
    (pkg/"node_modules/@testmuai").install "lib/node_modules/@testmuai/rook-#{tag}"

    # The tarball's package name marks a curl install, which `rook update`
    # would report as a conflict inside a keg. This keg is the published package.
    manifest = JSON.pretty_generate(JSON.parse((pkg/"package.json").read).merge("name" => "@testmuai/rook"))
    (pkg/"package.json").atomic_write "#{manifest}\n"

    # The executable finds its main package through ROOK_MAIN_PACKAGE and
    # checks that it is rook at the executable's own version.
    (libexec/"bin/rook").write <<~SH
      #!/bin/sh
      ROOK_MAIN_PACKAGE="#{pkg}"
      export ROOK_MAIN_PACKAGE
      exec "#{pkg}/node_modules/@testmuai/rook-#{tag}/bin/rook" "$@"
    SH
    chmod 0755, libexec/"bin/rook"

    # The keg's identity record, which `rook update` reads five levels above
    # the package. Homebrew's INSTALL_RECEIPT.json names no formula, so it
    # cannot say the keg is rook's. Written atomically, so a failed write never
    # leaves a truncated marker. No absolute paths in it.
    marker = JSON.generate({ v: 1, formula: name, version: version.to_s })
    (prefix/"rook-keg-marker.json").atomic_write "#{marker}\n"

    bin.install_symlink libexec/"bin/rook"
  end

  test do
    assert_match version.to_s, shell_output("#{bin}/rook --version")

    pkg = libexec/"lib/node_modules/@testmuai/rook"
    assert_equal "@testmuai/rook", JSON.parse((pkg/"package.json").read)["name"]
    assert_equal prefix, pkg.parent.parent.parent.parent.parent,
                 "the keg marker is no longer five levels above the package"
    assert_equal({ "v" => 1, "formula" => name, "version" => version.to_s },
                 JSON.parse((prefix/"rook-keg-marker.json").read))
  end
end
