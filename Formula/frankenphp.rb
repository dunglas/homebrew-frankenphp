class Frankenphp < Formula
  desc "Modern PHP app server"
  homepage "https://frankenphp.dev"
  url "https://github.com/php/frankenphp/archive/refs/tags/v1.14.1.tar.gz"
  sha256 "3d4db2de73c2e81522cbf1123a8ad3fa9dff3b591de0b1345572944cd5e61c6b"
  license "MIT"
  revision 1
  head "https://github.com/dunglas/frankenphp.git", branch: "main"

  bottle do
    root_url "https://ghcr.io/v2/dunglas/frankenphp"
    manifest_sha256 "34636174e1a112ec098a7466fa54c7b3f586dd5e23ba6780718dc84fcf65c4c5"
    sha256 cellar: :any, arm64_sequoia: "d0b4ecd6305b08db676614869f901cc9497ca99a35be31bed3c1dc20c511587e"
    sha256 cellar: :any, x86_64_linux:  "fc9d2f36e84aced8b7db44b78f4673360754feab54ba5393ebd4d6d28014aca1"
  end

  depends_on "go" => :build
  depends_on "pkgconf" => :build

  depends_on "argon2"
  depends_on "brotli"
  depends_on "capstone"
  depends_on "freetds"
  depends_on "gd"
  depends_on "gettext"
  depends_on "gmp"
  depends_on "icu4c@78"
  depends_on "libpq"
  depends_on "libsodium"
  depends_on "libzip"
  depends_on "oniguruma"
  depends_on "openssl@4"
  depends_on "pcre2"
  depends_on "shivammathur/php/php-zts"
  depends_on "sqlite"
  depends_on "unixodbc"
  depends_on "watcher"

  def install
    php_config = "#{formula_opt_bin("shivammathur/php/php-zts")}/php-config"
    php_config_libs = Utils.safe_popen_read(php_config, "--libs").strip

    lib_path = OS.mac? ? " -L#{MacOS.sdk_path}/usr/lib" : ""
    ENV["CGO_CFLAGS"] = Utils.safe_popen_read(php_config, "--includes") + " -DFRANKENPHP_VERSION=#{version}"
    # libpq pulls in a newer ICU, link the one php-zts uses
    icu_path = "-L#{formula_opt_lib("icu4c@78")} "
    ENV["CGO_LDFLAGS"] = icu_path + Utils.safe_popen_read(php_config, "--ldflags").strip + php_config_libs + lib_path

    tags = %w[nobadger nomysql nopgx]
    php_version = Formula["shivammathur/php/php-zts"].version
    ldflags = [
      "-s -w",
      "-X \"github.com/caddyserver/caddy/v2.CustomVersion=FrankenPHP v#{version} (Homebrew) PHP #{php_version} Caddy\"",
      "-X github.com/caddyserver/caddy/v2.CustomBinaryName=frankenphp",
      "-X \"github.com/caddyserver/caddy/v2/modules/caddyhttp.ServerHeader=FrankenPHP Caddy\"",
    ]

    cd "caddy/frankenphp" do
      system "go", "build", *std_go_args(ldflags:, tags:), "."
    end
  end

  def caveats
    <<~EOS
      When running the provided service, frankenphp's data dir will be set as
        `#{HOMEBREW_PREFIX}/var/lib`
        instead of the default location found at https://caddyserver.com/docs/conventions#data-directory
    EOS
  end

  service do
    run [opt_bin/"frankenphp", "run", "--config", etc/"Caddyfile"]
    keep_alive true
    environment_variables XDG_DATA_HOME: "#{HOMEBREW_PREFIX}/var/lib"
  end

  test do
    port1 = free_port
    port2 = free_port

    (testpath/"Caddyfile").write <<~EOS
      {
        admin 127.0.0.1:#{port1}
      }

      http://127.0.0.1:#{port2} {
        encode br
        respond "Hello, FrankenPHP!"
      }
    EOS

    fork do
      exec bin/"frankenphp", "run", "--config", testpath/"Caddyfile"
    end
    sleep 2

    assert_match "\":#{port2}\"",
                 shell_output("curl -s http://127.0.0.1:#{port1}/config/apps/http/servers/srv0/listen/0")
    assert_match "Hello, FrankenPHP!", shell_output("curl -s http://127.0.0.1:#{port2}")

    assert_match version.to_s, shell_output("#{bin}/frankenphp version")
  end
end
