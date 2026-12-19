# frozen_string_literal: true

RSpec.describe "health commands" do
  let(:fake) { FakeApiClient.new }

  describe "health" do
    it "prints auto" do
      fake.stub(:get, "/apps/myapp", returns: { "health_check_mode" => "auto", "health_check_path" => nil })
      expect(CliRunner.run("health", "myapp", api: fake).stdout).to include("health check: auto")
    end

    it "prints the owner's path" do
      fake.stub(:get, "/apps/myapp", returns: { "health_check_mode" => "path", "health_check_path" => "/up" })
      expect(CliRunner.run("health", "myapp", api: fake).stdout).to include("health check: path /up")
    end

    it "prints off with the automatic fallback date and reason" do
      fake.stub(:get, "/apps/myapp", returns: { "health_check_mode" => "off",
                                                "health_check_fallback_at" => "2026-12-19T03:04:05Z",
                                                "health_check_fallback_reason" => "no HTTP answer on port 5000" })
      expect(CliRunner.run("health", "myapp", api: fake).stdout)
        .to include("health check: off (turned off automatically on 2026-12-19: no HTTP answer on port 5000)")
    end

    it "prints plain off when the owner turned it off" do
      fake.stub(:get, "/apps/myapp", returns: { "health_check_mode" => "off" })
      expect(CliRunner.run("health", "myapp", api: fake).stdout).to include("health check: off\n")
    end

    it "aborts with usage without APP" do
      result = CliRunner.run("health", api: fake)
      expect(result.exit_code).not_to eq(0)
      expect(result.stderr).to include("Usage: wokku health APP")
    end
  end

  describe "health:set" do
    it "sets a path" do
      fake.stub(:patch, "/apps/myapp", returns: { "health_check_mode" => "path", "health_check_path" => "/up" })
      result = CliRunner.run("health:set", "myapp", "/up", api: fake)
      expect(result.exit_code).to eq(0)
      expect(fake.calls.first.body).to eq(health_check_mode: "path", health_check_path: "/up")
      expect(result.stdout).to include("health check: path /up")
      expect(result.stdout).to include("takes effect on the next deploy or restart")
    end

    it "sets auto" do
      fake.stub(:patch, "/apps/myapp", returns: { "health_check_mode" => "auto" })
      CliRunner.run("health:set", "myapp", "auto", api: fake)
      expect(fake.calls.first.body).to eq(health_check_mode: "auto")
    end

    it "sets off" do
      fake.stub(:patch, "/apps/myapp", returns: { "health_check_mode" => "off" })
      expect(CliRunner.run("health:set", "myapp", "off", api: fake).stdout).to include("health check: off")
      expect(fake.calls.first.body).to eq(health_check_mode: "off")
    end

    it "aborts with usage when an argument is missing or not a mode/path" do
      [ %w[health:set], %w[health:set myapp], %w[health:set myapp up] ].each do |args|
        result = CliRunner.run(*args, api: fake)
        expect(result.exit_code).not_to eq(0)
        expect(result.stderr).to include("Usage: wokku health:set APP auto|off|/path")
      end
      expect(fake.calls).to be_empty
    end

    it "surfaces the API's 422 message" do
      fake.stub(:patch, "/apps/myapp", raises: Wokku::ApiClient::Error.new("Health check path is invalid"))
      result = CliRunner.run("health:set", "myapp", "/a b", api: fake)
      expect(result.exit_code).not_to eq(0)
      expect(result.stderr).to include("Health check path is invalid")
    end
  end
end
