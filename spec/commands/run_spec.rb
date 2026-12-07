# frozen_string_literal: true

RSpec.describe "run commands" do
  let(:fake) { FakeApiClient.new }

  describe "run" do
    it "starts the run, polls to completion, prints output and exits with its code" do
      fake.stub(:post, "/apps/a/run", returns: { "run_id" => "r1" })
      fake.stub(:get, "/apps/a/runs/r1", returns: { "run_id" => "r1", "status" => "failed", "exit_code" => 3, "output" => "boom" })
      result = CliRunner.run("run", "a", "--", "rake", "x", api: fake)
      expect(fake.calls.first.body).to eq(command: "rake x")
      expect(result.stdout).to include("boom")
      expect(result.stderr).to include("Run r1 started")
      expect(result.exit_code).to eq(3)
    end

    it "keeps each argument's quoting (the shell on the server re-splits the string)" do
      fake.stub(:post, "/apps/a/run", returns: { "run_id" => "r1" })
      fake.stub(:get, "/apps/a/runs/r1", returns: { "status" => "succeeded", "exit_code" => 0 })
      CliRunner.run("run", "a", "--", "bin/rails", "runner", "puts(1)", api: fake)
      expect(fake.calls.first.body).to eq(command: "bin/rails runner puts\\(1\\)")
    end

    it "passes a single quoted string through as shell (pipes, &&)" do
      fake.stub(:post, "/apps/a/run", returns: { "run_id" => "r1" })
      fake.stub(:get, "/apps/a/runs/r1", returns: { "status" => "succeeded", "exit_code" => 0 })
      CliRunner.run("run", "a", "--", "bin/rails db:migrate && echo done", api: fake)
      expect(fake.calls.first.body).to eq(command: "bin/rails db:migrate && echo done")
    end

    it "exits 0 on success" do
      fake.stub(:post, "/apps/a/run", returns: { "run_id" => "r1" })
      fake.stub(:get, "/apps/a/runs/r1", returns: { "status" => "succeeded", "exit_code" => 0, "output" => "ok" })
      expect(CliRunner.run("run", "a", "--", "true", api: fake).exit_code).to eq(0)
    end

    it "warns on stderr when the output hit the 64 KB tail cap" do
      fake.stub(:post, "/apps/a/run", returns: { "run_id" => "r1" })
      fake.stub(:get, "/apps/a/runs/r1", returns: { "status" => "succeeded", "exit_code" => 0, "output" => "x" * 65_536 })
      r = CliRunner.run("run", "a", "--", "true", api: fake)
      expect(r.stderr).to include("only the last 64 KB")
      expect(r.stdout.bytesize).to be >= 65_536
    end

    it "does not warn for short output" do
      fake.stub(:post, "/apps/a/run", returns: { "run_id" => "r1" })
      fake.stub(:get, "/apps/a/runs/r1", returns: { "status" => "succeeded", "exit_code" => 0, "output" => "ok" })
      expect(CliRunner.run("run", "a", "--", "true", api: fake).stderr).not_to include("64 KB")
    end

    it "with -it opens an interactive session over the terminal socket instead of polling" do
      expect(Wokku::Commands::Shell).to receive(:run!)
        .with(mode: "exec", target_kind: :app, target: "a", argv: ["bin/rails", "console"], force_tty: true)
      CliRunner.run("run", "a", "-it", "--", "bin/rails", "console", api: fake)
      expect(fake.calls).to be_empty
    end

    it "accepts -i -t and --interactive as the same flag" do
      allow(Wokku::Commands::Shell).to receive(:run!)
      CliRunner.run("run", "-i", "-t", "a", "--", "psql", api: fake)
      CliRunner.run("run", "--interactive", "a", "--", "psql", api: fake)
      expect(Wokku::Commands::Shell).to have_received(:run!)
        .with(hash_including(target: "a", argv: ["psql"], force_tty: true)).twice
    end

    it "aborts without a command" do
      expect(CliRunner.run("run", "a", api: fake).exit_code).not_to eq(0)
    end
  end

  describe "run:status" do
    it "GETs the run" do
      fake.stub(:get, "/apps/a/runs/r1", returns: { "status" => "pending" })
      result = CliRunner.run("run:status", "a", "r1", api: fake)
      expect(result.stdout).to include("pending")
    end
  end
end
