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
end
