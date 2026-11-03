class DevexCli < Formula
  desc "Automating development gruntwork"
  homepage "https://miguelaferreira.gitbook.io/devex/devex-cli/overview"
  license "Unlicense"

  livecheck do
    url :stable
    strategy :github_latest
  end

  on_macos do
    on_arm do
      url "https://github.com/miguelaferreira/devex-cli/releases/download/v1.2.12/devex-macOS-arm64-v1.2.12"
      sha256 "522dd28485cb7837f566cfde2662169593fdd8d2728e248639407ce889bf0535"
    end

    # There is no native macOS Intel binary. The (arm64) url below only lets the formula load
    # on Intel Macs, where `disable!` refuses the install and points to the JVM build.
    on_intel do
      url "https://github.com/miguelaferreira/devex-cli/releases/download/v1.2.12/devex-macOS-arm64-v1.2.12"
      sha256 "522dd28485cb7837f566cfde2662169593fdd8d2728e248639407ce889bf0535"

      disable! date:    "2026-01-01",
               because: "has no native build for Intel Macs; use miguelaferreira/tools/devex-cli-jdk instead"
    end
  end

  on_linux do
    on_arm do
      url "https://github.com/miguelaferreira/devex-cli/releases/download/v1.2.12/devex-Linux-arm64-v1.2.12"
      sha256 "e7bd58e9ae16c81d56db109818d62eb0980bb9f939fe0bccc8b9f4caccdb0bad"
    end
    on_intel do
      url "https://github.com/miguelaferreira/devex-cli/releases/download/v1.2.12/devex-Linux-amd64-v1.2.12"
      sha256 "c447df7a4c0d23d91d3e8f2747316d61a92a0bbc3370f4f2e041c816a1405c32"
    end
  end

  conflicts_with "miguelaferreira/tools/devex-cli-jdk", because: "both install a `devex` executable"

  def install
    # The download is the standalone native executable, named after its release asset.
    bin.install Dir["devex-*"].first => "devex"
  end

  def caveats
    <<~EOS
      Documentation: https://miguelaferreira.gitbook.io/devex/devex-cli/overview
    EOS
  end

  test do
    assert_match version.to_s, shell_output("#{bin}/devex -V")
  end
end
