class DevexCliJdk < Formula
  desc "Automating development gruntwork"
  homepage "https://miguelaferreira.gitbook.io/devex/devex-cli/overview"
  url "https://github.com/miguelaferreira/devex-cli/archive/refs/tags/v1.2.12.tar.gz"
  sha256 "01ba8152e6bc96e7d99b2fa2981087c23de93e6684dec42c8b261ee8eb99bbd4"
  license "Unlicense"
  head "https://github.com/miguelaferreira/devex-cli.git", branch: "main"

  livecheck do
    url :stable
    strategy :github_latest
  end

  depends_on "openjdk@25"

  conflicts_with "miguelaferreira/tools/devex-cli", because: "both install a `devex` executable"

  def install
    # Build with the JDK the launcher will run on, not whatever `java` is first on PATH.
    ENV["JAVA_HOME"] = Language::Java.java_home("25")

    system "./gradlew", "--no-daemon", "shadowJar", "-x", "test"

    # The jar is named after the VERSION file in the source tree (not Homebrew's `HEAD` version).
    jar = Dir["build/libs/devex-*-all.jar"].first
    odie "shadow jar not found in build/libs" if jar.nil?
    libexec.install jar
    # Always run on openjdk@25: the jar targets Java 25 (class file 69), so an older
    # JAVA_HOME exported by the user must not take precedence (write_jar_script's would).
    java_home = Language::Java.java_home("25")
    (bin/"devex").write <<~SH
      #!/bin/bash
      export JAVA_HOME="#{java_home}"
      exec "${JAVA_HOME}/bin/java" -jar "#{libexec/File.basename(jar)}" "$@"
    SH
  end

  def caveats
    <<~EOS
      Documentation: https://miguelaferreira.gitbook.io/devex/devex-cli/overview
    EOS
  end

  test do
    # The launcher must pin openjdk@25 rather than rely on the caller's JAVA_HOME.
    assert_match formula_opt_prefix("openjdk@25").to_s, (bin/"devex").read

    output = shell_output("#{bin}/devex -V")
    assert_match(head? ? "devex cli" : version.to_s, output)
  end
end
