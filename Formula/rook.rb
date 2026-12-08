# typed: false
# frozen_string_literal: true

require "json"

class Rook < Formula
  desc "Agent assurance from the terminal"
  homepage "https://github.com/LambdaTest/rook"
  # update-formula.yml rewrites this line and every url/sha256 pair below.
  # `brew audit` reports it as redundant with the version in the URLs. It stays:
  # the release pipeline and brew-smoke read the formula's version from it.
  version "0.1.27"
  # Proprietary: governed by the TestMu AI Terms of Service
  # https://www.testmuai.com/legal/terms-of-service/
  license :cannot_represent

  # The release's own tarballs, one per platform. Each holds rook's executable
  # and the files it reads, so nothing is built or fetched at install time.
  on_macos do
    on_arm do
      url "https://github.com/LambdaTest/rook/releases/download/v0.1.27/rook-0.1.27-darwin-arm64.tar.gz"
      sha256 "fcbc877f1546156d9b82165e8ec85ea166f085324bfc9c97782a65fe4503a776"
    end
    on_intel do
      url "https://github.com/LambdaTest/rook/releases/download/v0.1.27/rook-0.1.27-darwin-x64.tar.gz"
      sha256 "9a958f121e7449637488af97b5c462e4b950afd42bef0fa7829210b0b783562c"
    end
  end

  on_linux do
    on_arm do
      url "https://github.com/LambdaTest/rook/releases/download/v0.1.27/rook-0.1.27-linux-arm64.tar.gz"
      sha256 "653e2b7eea973cda477abbbed983e45ee213316ad4d2255a0340fa846ed1d99e"
    end
    on_intel do
      url "https://github.com/LambdaTest/rook/releases/download/v0.1.27/rook-0.1.27-linux-x64.tar.gz"
      sha256 "80b2e98b6beb7d078e0ec15a5b88aebfaaa80a32274be9806350a4867a99f90e"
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
