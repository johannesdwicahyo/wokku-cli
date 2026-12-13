# frozen_string_literal: true

RSpec.describe "drains (log drain) commands" do
  let(:fake) { FakeApiClient.new }
  let(:drain) do
    { "id" => "d1", "kind" => "https", "url" => "https://logs.example.com/…", "enabled" => true,
      "last_error" => nil, "last_success_at" => "2026-12-12T01:00:00Z" }
  end

  describe "drains" do
    it "lists drains as a table" do
      fake.stub(:get, "/apps/my-app/log_drains", returns: [ drain ])
      result = CliRunner.run("drains", "my-app", api: fake)
      expect(result.exit_code).to eq(0)
      expect(result.stdout).to include("ID", "KIND", "URL", "LAST_ERROR", "LAST_SUCCESS", "d1", "https://logs.example.com/…", "2026-12-12T01:00:00Z")
    end

    it "says so when there are none" do
      fake.stub(:get, "/apps/my-app/log_drains", returns: [])
      expect(CliRunner.run("drains", "my-app", api: fake).stdout).to include("No log drains.")
    end

    it "passes --json through" do
      fake.stub(:get, "/apps/my-app/log_drains", returns: [ drain ])
      expect(JSON.parse(CliRunner.run("drains", "my-app", api: fake, json: true).stdout)).to eq([ drain ])
    end

    it "aborts without APP" do
      expect(CliRunner.run("drains", api: fake).exit_code).not_to eq(0)
    end
  end

  describe "drains:add" do
    before { fake.stub(:post, "/apps/my-app/log_drains", returns: drain) }

    it "POSTs only the url when no flags are given" do
      result = CliRunner.run("drains:add", "my-app", "https://logs.example.com/in", api: fake)
      expect(result.exit_code).to eq(0)
      expect(fake.calls.last.body).to eq({ url: "https://logs.example.com/in" })
      expect(result.stdout).to include("Added log drain d1", "https://logs.example.com/…")
    end

    it "sends --token and --kind but never prints the token" do
      result = CliRunner.run("drains:add", "my-app", "syslog+tls://h.example.com:6514", "--token", "s3cret", "--kind", "syslog", api: fake)
      expect(fake.calls.last.body).to eq({ url: "syslog+tls://h.example.com:6514", token: "s3cret", kind: "syslog" })
      expect(result.stdout + result.stderr).not_to include("s3cret")
    end

    it "prints the created drain with --json" do
      out = CliRunner.run("drains:add", "my-app", "https://logs.example.com/in", api: fake, json: true).stdout
      expect(JSON.parse(out)).to eq(drain)
    end

    it "aborts without URL" do
      expect(CliRunner.run("drains:add", "my-app", api: fake).exit_code).not_to eq(0)
    end

    it "surfaces a 422 without echoing the token" do
      fake.stub(:post, "/apps/my-app/log_drains", raises: Wokku::ApiClient::Error.new("Error: URL must be public"))
      result = CliRunner.run("drains:add", "my-app", "http://10.0.0.1", "--token", "s3cret", api: fake)
      expect(result.exit_code).not_to eq(0)
      expect(result.stderr).to include("URL must be public")
      expect(result.stdout + result.stderr).not_to include("s3cret")
    end
  end

  describe "drains:remove" do
    it "DELETEs the drain (200 with message)" do
      fake.stub(:get, "/apps/my-app/log_drains", returns: [ drain ])
      fake.stub(:delete, "/apps/my-app/log_drains/d1", returns: { "message" => "removed" })
      result = CliRunner.run("drains:remove", "my-app", "d1", api: fake)
      expect(result.exit_code).to eq(0)
      expect(result.stdout).to include("Removed log drain d1")
    end

    it "handles an empty 204 body, and --json" do
      fake.stub(:get, "/apps/my-app/log_drains", returns: [ drain ])
      fake.stub(:delete, "/apps/my-app/log_drains/d1", returns: "")
      expect(CliRunner.run("drains:remove", "my-app", "d1", api: fake).exit_code).to eq(0)
      out = CliRunner.run("drains:remove", "my-app", "d1", api: fake, json: true).stdout
      expect(JSON.parse(out)).to eq({ "id" => "d1", "removed" => true })
    end

    it "says the drain is unknown (not the app) and does not DELETE" do
      fake.stub(:get, "/apps/my-app/log_drains", returns: [ drain ])
      result = CliRunner.run("drains:remove", "my-app", "badid", api: fake)
      expect(result.exit_code).not_to eq(0)
      expect(result.stderr).to include("No log drain \x27badid\x27 on app my-app")
      expect(fake.calls.map(&:method)).not_to include(:delete)
    end

    it "reports an unknown app" do
      fake.stub(:get, "/apps/nope/log_drains", raises: Wokku::ApiClient::Error.new("No app named \x27nope\x27"))
      result = CliRunner.run("drains:remove", "nope", "d1", api: fake)
      expect(result.exit_code).not_to eq(0)
      expect(result.stderr).to include("No app named \x27nope\x27")
    end

    it "is silent with --quiet" do
      fake.stub(:get, "/apps/my-app/log_drains", returns: [ drain ])
      fake.stub(:delete, "/apps/my-app/log_drains/d1", returns: "")
      expect(CliRunner.run("drains:remove", "my-app", "d1", api: fake, quiet: true).stdout).to eq("")
    end

    it "aborts without DRAIN_ID" do
      expect(CliRunner.run("drains:remove", "my-app", api: fake).exit_code).not_to eq(0)
    end
  end
end
