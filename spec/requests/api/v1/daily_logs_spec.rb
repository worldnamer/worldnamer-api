require "rails_helper"

RSpec.describe "/api/v1/daily_logs/:date", type: :request do
  let!(:user) { create(:user, username: "john") }

  def token_for(account = user)
    login(username: account.username)
    response.parsed_body.fetch("access_token")
  end

  describe "GET /api/v1/daily_logs/:date" do
    it "returns blank answers for a day with no log" do
      get "/api/v1/daily_logs/2026-11-28", headers: bearer(token_for)

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body).to eq(
        "daily_log" => { "date" => "2026-11-28", "yesterday" => "", "excited_about" => "", "plans" => "", "struggling_with" => "" }
      )
      expect(DailyLog.count).to eq(0)
    end

    it "returns the caller's saved answers for that day" do
      create(:daily_log, user: user, date: Date.new(2026, 11, 28), yesterday: "Shipped it.", plans: "Write the spec.")
      create(:daily_log, user: user, date: Date.new(2026, 11, 27), yesterday: "Other day.")

      get "/api/v1/daily_logs/2026-11-28", headers: bearer(token_for)

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body).to eq(
        "daily_log" => { "date" => "2026-11-28", "yesterday" => "Shipped it.", "excited_about" => "", "plans" => "Write the spec.", "struggling_with" => "" }
      )
    end

    it "never returns another user's log for the same day" do
      create(:daily_log, user: create(:user), date: Date.new(2026, 11, 28), yesterday: "Not John's")

      get "/api/v1/daily_logs/2026-11-28", headers: bearer(token_for)

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body).to eq(
        "daily_log" => { "date" => "2026-11-28", "yesterday" => "", "excited_about" => "", "plans" => "", "struggling_with" => "" }
      )
    end

    it "answers 401 on GET without a token" do
      get "/api/v1/daily_logs/2026-11-28"

      expect(response).to have_http_status(:unauthorized)
      expect(response.parsed_body).to match(expected_unauthenticated_body)

      get "/api/v1/daily_logs/2026-11-28", headers: bearer("this.is.notajwt")

      expect(response).to have_http_status(:unauthorized)
      expect(response.parsed_body).to match(expected_unauthenticated_body)
    end

    it "answers 400 on GET for a date that is not a real date" do
      headers = bearer(token_for)

      %w[abc 2026-02-30 2026-13-01 20261128 2026-11-5 1899-12-31].each do |date|
        get "/api/v1/daily_logs/#{date}", headers: headers

        expect(response).to have_http_status(:bad_request), "expected 400 for #{date}"
        expect(response.parsed_body).to eq(
          "error" => { "code" => "bad_request", "message" => "Date must be a real date in the form YYYY-MM-DD." }
        )
      end
    end
  end

  describe "PATCH /api/v1/daily_logs/:date" do
    it "creates the day's log on the first save and answers 200 with every answer" do
      patch "/api/v1/daily_logs/2026-11-28", params: { daily_log: { yesterday: "Shipped it." } }, as: :json, headers: bearer(token_for)

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body).to eq(
        "daily_log" => { "date" => "2026-11-28", "yesterday" => "Shipped it.", "excited_about" => "", "plans" => "", "struggling_with" => "" }
      )
      expect(user.daily_logs.sole).to have_attributes(date: Date.new(2026, 11, 28), yesterday: "Shipped it.")
    end

    it "changes only the answers sent and keeps one row for the day" do
      create(:daily_log, user: user, date: Date.new(2026, 11, 28), yesterday: "A", plans: "B")
      headers = bearer(token_for)

      patch "/api/v1/daily_logs/2026-11-28", params: { daily_log: { plans: "C" } }, as: :json, headers: headers

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body).to eq(
        "daily_log" => { "date" => "2026-11-28", "yesterday" => "A", "excited_about" => "", "plans" => "C", "struggling_with" => "" }
      )

      patch "/api/v1/daily_logs/2026-11-28", params: { daily_log: { excited_about: "D" } }, as: :json, headers: headers

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body).to eq(
        "daily_log" => { "date" => "2026-11-28", "yesterday" => "A", "excited_about" => "D", "plans" => "C", "struggling_with" => "" }
      )
      expect(DailyLog.count).to eq(1)
    end

    it "answers 422 validation_failed when an answer is too long" do
      create(:daily_log, user: user, date: Date.new(2026, 11, 28), yesterday: "Kept")

      patch "/api/v1/daily_logs/2026-11-28", params: { daily_log: { yesterday: "a" * 10_001 } }, as: :json, headers: bearer(token_for)

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.parsed_body).to eq(
        "error" => { "code" => "validation_failed", "message" => "Yesterday is too long (maximum is 10000 characters)." }
      )
      expect(user.daily_logs.find_by(date: Date.new(2026, 11, 28))).to have_attributes(yesterday: "Kept")
    end

    it "ignores user_id and date in the body" do
      other = create(:user)

      patch "/api/v1/daily_logs/2026-11-28",
        params: { user_id: other.id, daily_log: { yesterday: "Mine", user_id: other.id, date: "2020-01-01", id: 9999 } },
        as: :json, headers: bearer(token_for)

      expect(response).to have_http_status(:ok)
      expect(user.daily_logs.sole).to have_attributes(date: Date.new(2026, 11, 28), yesterday: "Mine")
      expect(other.daily_logs).to be_empty
    end

    it "answers 400 bad_request when the daily_log key is missing" do
      patch "/api/v1/daily_logs/2026-11-28", params: {}, as: :json, headers: bearer(token_for)

      expect(response).to have_http_status(:bad_request)
      expect(response.parsed_body).to eq(
        "error" => { "code" => "bad_request", "message" => "Request body is malformed." }
      )
      expect(DailyLog.count).to eq(0)
    end

    it "answers 400 on PATCH for a bad date and writes nothing" do
      headers = bearer(token_for)

      %w[abc 2026-02-30 20261128 1899-12-31].each do |date|
        patch "/api/v1/daily_logs/#{date}", params: { daily_log: { yesterday: "x" } }, as: :json, headers: headers

        expect(response).to have_http_status(:bad_request), "expected 400 for #{date}"
        expect(response.parsed_body).to eq(
          "error" => { "code" => "bad_request", "message" => "Date must be a real date in the form YYYY-MM-DD." }
        )
      end

      expect(DailyLog.count).to eq(0)
    end

    it "answers 401 on PATCH without a token and writes nothing" do
      patch "/api/v1/daily_logs/2026-11-28", params: { daily_log: { yesterday: "x" } }, as: :json

      expect(response).to have_http_status(:unauthorized)
      expect(response.parsed_body).to match(expected_unauthenticated_body)

      patch "/api/v1/daily_logs/2026-11-28", params: { daily_log: { yesterday: "x" } }, as: :json, headers: bearer("this.is.notajwt")

      expect(response).to have_http_status(:unauthorized)
      expect(response.parsed_body).to match(expected_unauthenticated_body)
      expect(DailyLog.count).to eq(0)
    end
  end
end
