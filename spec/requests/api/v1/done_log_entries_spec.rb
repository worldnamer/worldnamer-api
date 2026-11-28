require "rails_helper"

# One describe per endpoint.
RSpec.describe "/api/v1/done_log_entries", type: :request do
  let!(:user) { create(:user, username: "john") }

  def token_for(account = user)
    login(username: account.username)
    response.parsed_body.fetch("access_token")
  end

  def expect_unauthenticated
    expect(response).to have_http_status(:unauthorized)
    expect(response.parsed_body).to match(expected_unauthenticated_body)
  end

  def expect_not_found
    expect(response).to have_http_status(:not_found)
    expect(response.parsed_body).to eq("error" => { "code" => "not_found", "message" => "Not found." })
  end

  def expect_error(status, code, message)
    expect(response).to have_http_status(status)
    expect(response.parsed_body).to eq("error" => { "code" => code, "message" => message })
  end

  describe "GET /api/v1/done_log_entries" do
    it "returns 401 unauthenticated with no token on GET done log entries" do
      get "/api/v1/done_log_entries?date=2026-11-28"

      expect_unauthenticated
    end

    it "answers 400 bad_request for a missing or unreal date" do
      headers = { "Authorization" => "Bearer #{token_for}" }

      [ nil, "2026-02-30", "20261128", "2026-11-5", "1899-12-31" ].each do |date|
        query = date ? "?date=#{date}" : ""
        get "/api/v1/done_log_entries#{query}", headers: headers

        expect_error(:bad_request, "bad_request", "Date must be a real date in the form YYYY-MM-DD.")
      end
    end

    it "returns the caller's lines for the day oldest first, each with only id and text, and an empty list for a day with none" do
      first = create(:done_log_entry, user: user, date: Date.new(2026, 11, 28), text: "First")
      second = create(:done_log_entry, user: user, date: Date.new(2026, 11, 28), text: "Second")
      third = create(:done_log_entry, user: user, date: Date.new(2026, 11, 28), text: "Third")
      headers = { "Authorization" => "Bearer #{token_for}" }

      get "/api/v1/done_log_entries?date=2026-11-28", headers: headers

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body).to eq(
        "done_log_entries" => [
          { "id" => first.id, "text" => "First" },
          { "id" => second.id, "text" => "Second" },
          { "id" => third.id, "text" => "Third" }
        ]
      )
      expect(response.headers["Cache-Control"]).to include("private")

      get "/api/v1/done_log_entries?date=2026-11-27", headers: headers

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body).to eq("done_log_entries" => [])
    end

    it "never lists another user's lines or lines of another day" do
      other = create(:user, username: "maria")
      create(:done_log_entry, user: other, date: Date.new(2026, 11, 28), text: "Not John's")
      john_line = create(:done_log_entry, user: user, date: Date.new(2026, 11, 28), text: "John's line")
      create(:done_log_entry, user: user, date: Date.new(2026, 11, 27), text: "Earlier day")
      headers = { "Authorization" => "Bearer #{token_for}" }

      get "/api/v1/done_log_entries?date=2026-11-28", headers: headers

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body).to eq(
        "done_log_entries" => [ { "id" => john_line.id, "text" => "John's line" } ]
      )
    end
  end
end
