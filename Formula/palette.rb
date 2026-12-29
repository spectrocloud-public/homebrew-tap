class Palette < Formula
  desc "Spectro Cloud Palette CLI"
  homepage "https://docs.spectrocloud.com/automation/palette-cli/"

  if OS.mac? && Hardware::CPU.arm?
    url "https://software.spectrocloud.com/palette-cli/v4.10.21/darwin-arm64/cli/palette"
    sha256 "64b75f5f9371f4ba09c7212ffc753b3d600444c24c6bc35b0d4a86f538c591e8"
  end

  depends_on arch: :arm64
  depends_on :macos

  def install
    chmod 0755, "palette"
    bin.install "palette"
    generate_completions_from_executable(bin/"palette", "completion")
  end

  test do
    assert_match "Palette CLI version: #{version}", shell_output("#{bin}/palette version")
  end
end
