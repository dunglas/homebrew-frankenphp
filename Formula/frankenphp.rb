class Frankenphp < Formula
  desc "Modern PHP app server"
  homepage "https://frankenphp.dev"
  url "https://github.com/php/frankenphp/archive/refs/tags/v1.14.3.tar.gz"
  sha256 "efc44948ef66ad6b961a2e7c4ec6332d25c4dc04c0bda608aa423fe72b9d1f9f"
  license "MIT"
  head "https://github.com/dunglas/frankenphp.git", branch: "main"

  bottle do
    root_url "https://ghcr.io/v2/dunglas/frankenphp"
    manifest_sha256 "8ef619d7951ef0d8357e29ae1d917b9c0c8457c72a2063e9c2cfec1b20684f3f"
    sha256 cellar: :any, arm64_sequoia: "62d2dcb950d3d702c6a1eba61cbf783eaa3cc633629ebf2140bc90c445cc8398"
    sha256 cellar: :any, x86_64_linux:  "e9ebdc34a90e86a727bba4d83dba07f022821101064fb8292b1549b8865e8fb9"
  end

  depends_on "go" => :build
  depends_on "pkgconf" => :build

  depends_on "brotli"
  depends_on "shivammathur/php/php-zts"
  depends_on "watcher"

  def install
    php_config = "#{formula_opt_bin("shivammathur/php/php-zts")}/php-config"

    ENV["CGO_CFLAGS"] = Utils.safe_popen_read(php_config, "--includes") + " -DFRANKENPHP_VERSION=#{version}"
    ENV["CGO_LDFLAGS"] = "-L#{formula_opt_lib("shivammathur/php/php-zts")}"
    ENV.append "CGO_LDFLAGS", "-L#{MacOS.sdk_path}/usr/lib" if OS.mac?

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
