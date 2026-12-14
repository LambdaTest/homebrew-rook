# typed: false
# frozen_string_literal: true

require "json"

class Rook < Formula
  desc "Agent assurance from the terminal"
  homepage "https://github.com/LambdaTest/rook"
  # update-formula.yml rewrites this line and every url/sha256 pair below.
  # `brew audit` reports it as redundant with the version in the URLs. It stays:
  # the release pipeline and brew-smoke read the formula's version from it.
  version "0.1.31"
  # Proprietary: governed by the TestMu AI Terms of Service
  # https://www.testmuai.com/legal/terms-of-service/
  license :cannot_represent

  # The release's own tarballs, one per platform. Each holds rook's executable
  # and the files it reads, so nothing is built or fetched at install time.
  on_macos do
    on_arm do
      url "https://github.com/LambdaTest/rook/releases/download/v0.1.31/rook-0.1.31-darwin-arm64.tar.gz"
      sha256 "5c9d60be2406898e2293a2d1ba699e8f08a28c0508294e58c68093bb82839c10"
    end
    on_intel do
      url "https://github.com/LambdaTest/rook/releases/download/v0.1.31/rook-0.1.31-darwin-x64.tar.gz"
      sha256 "0fca4216d41d0866df7c9842dda3cd624fcb2532b8adde19e6759434eee0e783"
    end
  end

  on_linux do
    on_arm do
      url "https://github.com/LambdaTest/rook/releases/download/v0.1.31/rook-0.1.31-linux-arm64.tar.gz"
      sha256 "2e7bee1f4426ec232537055d2def3221cc0ddcda9333d4b17a43e75b7743a44f"
    end
    on_intel do
      url "https://github.com/LambdaTest/rook/releases/download/v0.1.31/rook-0.1.31-linux-x64.tar.gz"
      sha256 "02ca0a74ae1b0b89800642b8774e16a0363771b45eac131ec850cc7883cf5b92"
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
