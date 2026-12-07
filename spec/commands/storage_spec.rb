# frozen_string_literal: true

RSpec.describe "storage (app data folders) commands" do
  let(:fake) { FakeApiClient.new }
  let(:listing) do
    { "folders" => [ { "path" => "/data", "source" => "user", "volume" => "my-app-data" } ],
      "ignored" => [], "volume_disk_gb" => 5, "volume_used_gb" => 1.2 }
  end

  describe "storage" do
    it "lists folders and disk usage" do
      fake.stub(:get, "/apps/my-app/storage", returns: listing)
      result = CliRunner.run("storage", "my-app", api: fake)
      expect(result.exit_code).to eq(0)
      expect(result.stdout).to include("PATH", "/data", "user", "my-app-data", "Paid disk: 5 GB · Used: 1.2 GB")
    end

    it "says so when there are no folders" do
      fake.stub(:get, "/apps/my-app/storage", returns: listing.merge("folders" => []))
      expect(CliRunner.run("storage", "my-app", api: fake).stdout).to include("No data folders.")
    end

    it "passes --json through" do
      fake.stub(:get, "/apps/my-app/storage", returns: listing)
      expect(JSON.parse(CliRunner.run("storage", "my-app", api: fake, json: true).stdout)).to eq(listing)
    end

    it "aborts without APP" do
      expect(CliRunner.run("storage", api: fake).exit_code).not_to eq(0)
    end
  end

  describe "storage:add" do
    it "POSTs the path and prints the message" do
      fake.stub(:post, "/apps/my-app/storage", returns: { "message" => "Added /data" })
      result = CliRunner.run("storage:add", "my-app", "/data", api: fake)
      expect(result.stdout).to include("Added /data")
      expect(fake.calls.last.body).to eq({ path: "/data" })
    end

    it "supports --json" do
      fake.stub(:post, "/apps/my-app/storage", returns: { "message" => "ok", "folder" => { "path" => "/data" } })
      expect(JSON.parse(CliRunner.run("storage:add", "my-app", "/data", api: fake, json: true).stdout)).to include("message" => "ok")
    end

    it "prints the API error and exits non-zero on a 422" do
      fake.stub(:post, "/apps/my-app/storage", raises: Wokku::ApiClient::Error.new("Path must be absolute"))
      result = CliRunner.run("storage:add", "my-app", "data", api: fake)
      expect(result.exit_code).not_to eq(0)
      expect(result.stderr).to include("Path must be absolute")
    end

    it "aborts without PATH" do
      expect(CliRunner.run("storage:add", "my-app", api: fake).exit_code).not_to eq(0)
    end
  end

  describe "storage:remove" do
    it "DELETEs with the path as an encoded query param and prints the message" do
      fake.stub(:delete, "/apps/my-app/storage?path=%2Fdata", returns: { "message" => "Removed /data" })
      result = CliRunner.run("storage:remove", "my-app", "/data", api: fake)
      expect(result.stdout).to include("Removed /data")
    end

    it "aborts without PATH" do
      expect(CliRunner.run("storage:remove", "my-app", api: fake).exit_code).not_to eq(0)
    end
  end
end
