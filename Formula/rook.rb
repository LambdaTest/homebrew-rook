# typed: false
# frozen_string_literal: true

require "json"

class Rook < Formula
  desc "Agent assurance from the terminal"
  homepage "https://github.com/LambdaTest/rook"
  # update-formula.yml rewrites this line and every url/sha256 pair below.
  # `brew audit` reports it as redundant with the version in the URLs. It stays:
  # the release pipeline and brew-smoke read the formula's version from it.
  version "0.3.4"
  # Proprietary: governed by the TestMu AI Terms of Service
  # https://www.testmuai.com/legal/terms-of-service/
  license :cannot_represent

  # The release's own tarballs, one per platform. Each holds rook's executable
  # and the files it reads, so nothing is built or fetched at install time.
  on_macos do
    on_arm do
      url "https://github.com/LambdaTest/rook/releases/download/v0.3.4/rook-0.3.4-darwin-arm64.tar.gz"
      sha256 "6c9da58000296ee40d4cd2ed9fafae48faa084cd1df688fcdc19dddcfa542684"
    end
    on_intel do
      url "https://github.com/LambdaTest/rook/releases/download/v0.3.4/rook-0.3.4-darwin-x64.tar.gz"
      sha256 "ce273306c236920c50cea4614a4e1ffcb87473e7c171f6584f6067c97ddbe09a"
    end
  end

  on_linux do
    on_arm do
      url "https://github.com/LambdaTest/rook/releases/download/v0.3.4/rook-0.3.4-linux-arm64.tar.gz"
      sha256 "ce33fd7a19167a9c05bb9323d216323b11a5545a67d0fca3d8bd2ecd573a4ce1"
    end
    on_intel do
      url "https://github.com/LambdaTest/rook/releases/download/v0.3.4/rook-0.3.4-linux-x64.tar.gz"
      sha256 "453cb9d6581d5f4723bc482d5ab8d18143c78c97312c6b906566a123a7278df9"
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
