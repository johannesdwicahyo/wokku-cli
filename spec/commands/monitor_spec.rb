# frozen_string_literal: true

RSpec.describe "monitor command" do
  let(:fake) { FakeApiClient.new }

  it "GETs /apps/APP/monitor and prints totals" do
    fake.stub(:get, "/apps/myapp/monitor?range=24h", returns: {
      "totals" => { "req_count" => 100, "rpm" => 0.07, "p50_ms" => 30, "p95_ms" => 180, "error_rate" => 0.01 },
      "recent_slow" => [{ "method" => "GET", "path" => "/a", "response_time_ms" => 1500, "status" => 200 }]
    })
    result = CliRunner.run("monitor", "myapp", api: fake)
    expect(result.exit_code).to eq(0)
    expect(result.stdout).to match(/req: 100/i)
    expect(result.stdout).to match(/p95: 180ms/i)
    expect(result.stdout).to match(/error rate: 1\.0%/i)
    expect(result.stdout).to match(%r{/a})
  end

  it "prints a friendly message on empty data" do
    fake.stub(:get, "/apps/myapp/monitor?range=24h", returns: { "totals" => { "req_count" => 0 }, "recent_slow" => [] })
    result = CliRunner.run("monitor", "myapp", api: fake)
    expect(result.stdout).to match(/no requests/i)
  end
end

RSpec.describe "monitor command: traffic (0.18.0)" do
  let(:fake) { FakeApiClient.new }
  let(:body) do
    { "totals" => { "req_count" => 100, "rpm" => 0.07, "p50_ms" => 30, "p95_ms" => 180, "error_rate" => 0.01 },
      "recent_slow" => [], "range" => "24h",
      "series" => [ { "t" => "2026-12-16T00:00:00Z", "count_2xx" => 90, "count_3xx" => 0, "error_4xx" => 5, "error_5xx" => 5 },
                    { "t" => "2026-12-16T00:05:00Z", "count_2xx" => 100, "count_3xx" => 0, "error_4xx" => 0, "error_5xx" => 0 } ],
      "open_alerts" => [ { "kind" => "errors_high", "opened_at" => "2026-12-16T00:10:00Z", "trigger" => {} } ],
      "traffic_alerts_enabled" => true }
  end

  it "defaults to range 24h and prints 5xx % over the series" do
    fake.stub(:get, "/apps/my-app/monitor?range=24h", returns: body)
    result = CliRunner.run("monitor", "my-app", api: fake)
    expect(result.exit_code).to eq(0)
    expect(fake.calls.last.path).to eq("/apps/my-app/monitor?range=24h")
    expect(result.stdout).to include("req: 100", "5xx: 2.5%")
  end

  it "passes --range 7d through" do
    fake.stub(:get, "/apps/my-app/monitor?range=7d", returns: body.merge("range" => "7d"))
    expect(CliRunner.run("monitor", "my-app", "--range", "7d", api: fake).exit_code).to eq(0)
    expect(fake.calls.last.path).to eq("/apps/my-app/monitor?range=7d")
  end

  it "prints one line per open alert" do
    fake.stub(:get, "/apps/my-app/monitor?range=24h", returns: body)
    expect(CliRunner.run("monitor", "my-app", api: fake).stdout).to include("ALERT errors_high since 2026-12-16T00:10:00Z")
  end

  it "prints alerts even when there were no requests in the last 24h" do
    fake.stub(:get, "/apps/my-app/monitor?range=24h", returns: body.merge("totals" => { "req_count" => 0 }, "series" => []))
    out = CliRunner.run("monitor", "my-app", api: fake).stdout
    expect(out).to include("ALERT errors_high", "no requests")
    expect(out).not_to include("5xx:")
  end

  it "passes --json through unchanged" do
    fake.stub(:get, "/apps/my-app/monitor?range=24h", returns: body)
    expect(JSON.parse(CliRunner.run("monitor", "my-app", api: fake, json: true).stdout)).to eq(body)
  end

  it "aborts with usage on an unknown range" do
    result = CliRunner.run("monitor", "my-app", "--range", "1y", api: fake)
    expect(result.exit_code).not_to eq(0)
    expect(result.stderr).to include("Usage: wokku monitor APP [--range 24h|7d|30d]")
    expect(fake.calls).to be_empty
  end
end
