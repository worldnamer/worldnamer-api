require "rails_helper"

# A daily log's answers are personal writing. They must reach neither the Rails log nor the OpenTelemetry spans.
RSpec.describe "Daily log leak checks on PATCH /api/v1/daily_logs/:date", type: :request do
  let!(:user) { create(:user, username: "john", password: "correct horse battery") }

  it "keeps daily log answers out of the request log and spans" do
    login(username: "john", password: "correct horse battery")
    token = JSON.parse(response.body).fetch("access_token")

    answers = {
      yesterday: "leak-yesterday-7f3a",
      excited_about: "leak-excited-7f3a",
      plans: "leak-plans-7f3a",
      struggling_with: "leak-struggling-7f3a"
    }

    log = request_logging do
      patch "/api/v1/daily_logs/2026-11-28", params: { daily_log: answers }, headers: bearer(token), as: :json
    end

    expect(response).to have_http_status(:ok)

    # Non-vacuous: the request really was logged, with its parameters filtered.
    expect(log).to include("Parameters:")
    expect(log).to include("[FILTERED]")
    expect(log).to include("/api/v1/daily_logs/2026-11-28")
    expect_none_of(answers.values, log)

    spans = captured_spans
    # Non-vacuous: the request was traced.
    expect(spans).not_to be_empty
    expect(dump_spans(spans)).to include("/api/v1/daily_logs/2026-11-28")
    expect_none_of(answers.values, dump_spans(spans))
  end
end
