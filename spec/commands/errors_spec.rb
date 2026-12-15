# frozen_string_literal: true

RSpec.describe "errors commands" do
  let(:fake) { FakeApiClient.new }
  let(:issue) do
    { "id" => "0123456789abcdef-uuid", "title" => "NoMethodError: undefined method 'x'", "culprit" => "app/models/user.rb in save",
      "level" => "error", "status" => "open", "event_count" => 42, "count_24h" => 7, "first_release" => 12,
      "first_seen_at" => "2026-12-14T01:00:00Z", "last_seen_at" => "2026-12-15T02:00:00Z" }
  end

  describe "errors" do
    it "lists open issues as a table" do
      fake.stub(:get, "/apps/my-app/issues?status=open", returns: [ issue ])
      result = CliRunner.run("errors", "my-app", api: fake)
      expect(result.exit_code).to eq(0)
      expect(result.stdout).to include("ID", "COUNT", "24H", "RELEASE", "LAST SEEN", "TITLE",
                                       "0123456789abcdef-uuid", "42", "7", "v12", "2026-12-15T02:00:00Z", "NoMethodError")
    end

    it "lists every status with --all" do
      fake.stub(:get, "/apps/my-app/issues", returns: [ issue ])
      expect(CliRunner.run("errors", "my-app", "--all", api: fake).exit_code).to eq(0)
      expect(fake.calls.last.path).to eq("/apps/my-app/issues")
    end

    it "says so when there are none" do
      fake.stub(:get, "/apps/my-app/issues?status=open", returns: [])
      expect(CliRunner.run("errors", "my-app", api: fake).stdout).to include("No open errors.")
    end

    it "passes --json through" do
      fake.stub(:get, "/apps/my-app/issues?status=open", returns: [ issue ])
      expect(JSON.parse(CliRunner.run("errors", "my-app", api: fake, json: true).stdout)).to eq([ issue ])
    end

    it "aborts without APP" do
      expect(CliRunner.run("errors", api: fake).exit_code).not_to eq(0)
    end
  end

  describe "errors:show" do
    let(:event) do
      { "event_id" => "ev1", "release" => "v12",
        "exception" => { "values" => [ { "type" => "NoMethodError", "value" => "undefined method 'x'",
          "stacktrace" => { "frames" => [
            { "filename" => "gems/rack.rb", "lineno" => 5, "in_app" => false, "context_line" => "rack internals" },
            { "filename" => "app/models/user.rb", "lineno" => 10, "function" => "save", "in_app" => true,
              "pre_context" => [ "def save" ], "context_line" => "  x.y", "post_context" => [ "end" ] }
          ] } } ] } }
    end

    it "prints title, culprit, in-app frames with context, and links" do
      fake.stub(:get, "/issues/abc", returns: issue.merge("latest_event" => event))
      out = CliRunner.run("errors:show", "abc", api: fake).stdout
      expect(out).to include("NoMethodError: undefined method 'x'", "app/models/user.rb in save",
                             "app/models/user.rb:10", "def save", "  x.y", "end", "Release: v12")
      expect(out).not_to include("rack internals")
    end

    it "copes with a pruned event" do
      fake.stub(:get, "/issues/abc", returns: issue.merge("latest_event" => nil))
      result = CliRunner.run("errors:show", "abc", api: fake)
      expect(result.exit_code).to eq(0)
      expect(result.stdout).to include("No stored event")
    end

    it "copes with odd payload shapes" do
      fake.stub(:get, "/issues/abc", returns: issue.merge("latest_event" => { "exception" => "boom" }))
      expect(CliRunner.run("errors:show", "abc", api: fake).exit_code).to eq(0)
    end
  end

  describe "errors:resolve / errors:ignore" do
    it "resolves" do
      fake.stub(:patch, "/issues/abc", returns: issue.merge("status" => "resolved"))
      result = CliRunner.run("errors:resolve", "abc", api: fake)
      expect(fake.calls.last.body).to eq({ status: "resolved" })
      expect(result.stdout).to include("Resolved NoMethodError: undefined method 'x'")
    end

    it "ignores" do
      fake.stub(:patch, "/issues/abc", returns: issue.merge("status" => "ignored"))
      result = CliRunner.run("errors:ignore", "abc", api: fake)
      expect(fake.calls.last.body).to eq({ status: "ignored" })
      expect(result.stdout).to include("Ignored NoMethodError: undefined method 'x'")
    end

    it "aborts without ID" do
      expect(CliRunner.run("errors:resolve", api: fake).exit_code).not_to eq(0)
    end
  end
end
