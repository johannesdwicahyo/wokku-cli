# frozen_string_literal: true

RSpec.describe "logs command" do
  let(:fake) { FakeApiClient.new }

  include_examples "passes APP through verbatim", command: "logs", path_pattern: "/apps/APP/logs?lines=100", api_method: :get

  it "GETs /apps/:id/logs and prints array entries" do
    fake.stub(:get, "/apps/5/logs?lines=100", returns: ["line1", "line2"])
    result = CliRunner.run("logs", "5", api: fake)
    expect(result.exit_code).to eq(0)
    expect(result.stdout).to include("line1").and include("line2")
  end

  it "honors --lines" do
    fake.stub(:get, "/apps/5/logs?lines=500", returns: [])
    result = CliRunner.run("logs", "5", "--lines", "500", api: fake)
    expect(result.exit_code).to eq(0)
    expect(fake.calls.first.path).to eq("/apps/5/logs?lines=500")
  end

  include_examples "respects --json",
    command: "logs",
    args: ["5"],
    path: "/apps/5/logs?lines=100",
    fake_response: ["line1", "line2"]

  describe "durable hash entries" do
    let(:durable) do
      {
        "logs" => [
          { "ts" => "2026-12-12T19:19:01+07:00", "container" => "web.1", "level" => "info", "line" => "Booting" },
          { "ts" => "2026-12-12T19:19:02+07:00", "container" => "web.1", "level" => "error", "line" => "Boom" }
        ],
        "source" => "durable"
      }
    end

    it "prints `ts container line` per entry, never a Ruby hash" do
      fake.stub(:get, "/apps/5/logs?lines=100", returns: durable)
      result = CliRunner.run("logs", "5", api: fake)
      expect(result.exit_code).to eq(0)
      expect(result.stdout).to eq(
        "2026-12-12T19:19:01+07:00 web.1 Booting\n" \
        "2026-12-12T19:19:02+07:00 web.1 Boom\n"
      )
      expect(result.stdout).not_to include("=>")
    end
  end

  describe "live string entries" do
    it "prints string entries unchanged" do
      fake.stub(:get, "/apps/5/logs?lines=100", returns: { "logs" => ["plain one", "plain two"], "source" => "live" })
      result = CliRunner.run("logs", "5", api: fake)
      expect(result.exit_code).to eq(0)
      expect(result.stdout).to eq("plain one\nplain two\n")
    end

    # The API's live fallback (no stored lines yet) renders the host's raw
    # output as ONE string, not an array: `.each` crashed on it in 0.19.0.
    it "prints a live string body as-is" do
      fake.stub(:get, "/apps/5/logs?lines=100", returns: { "logs" => "plain one\nplain two\n", "source" => "live" })
      result = CliRunner.run("logs", "5", api: fake)
      expect(result.exit_code).to eq(0)
      expect(result.stdout).to eq("plain one\nplain two\n")
    end
  end

  describe "--json with durable entries" do
    it "returns the raw JSON response" do
      payload = { "logs" => [{ "ts" => "t", "container" => "c", "level" => "info", "line" => "l" }], "source" => "durable" }
      fake.stub(:get, "/apps/5/logs?lines=100", returns: payload)
      result = CliRunner.run("logs", "5", "--json", api: fake)
      expect(result.exit_code).to eq(0)
      expect(JSON.parse(result.stdout)).to eq(payload)
    end
  end

  describe "--follow" do
    it "streams chunks via ApiClient#stream" do
      fake = FakeApiClient.new
      fake.stub(:get, "/apps/5/logs?follow=1", returns: ["chunk1\n", "chunk2\n"])
      result = CliRunner.run("logs", "5", "--follow", api: fake)
      expect(result.exit_code).to eq(0)
      expect(result.stdout).to eq("chunk1\nchunk2\n")
    end

    it "accepts -f as a short form" do
      fake = FakeApiClient.new
      fake.stub(:get, "/apps/5/logs?follow=1", returns: ["x\n"])
      result = CliRunner.run("logs", "5", "-f", api: fake)
      expect(result.exit_code).to eq(0)
      expect(result.stdout).to include("x")
    end
  end
end
