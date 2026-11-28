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

  describe "POST /api/v1/done_log_entries" do
    it "lists a line added after two others last on the next GET for its day" do
      create(:done_log_entry, user: user, date: Date.new(2026, 11, 28), text: "First")
      create(:done_log_entry, user: user, date: Date.new(2026, 11, 28), text: "Second")
      token = token_for

      post "/api/v1/done_log_entries",
           params: { done_log_entry: { date: "2026-11-28", text: "Third" } },
           headers: bearer(token),
           as: :json
      get "/api/v1/done_log_entries?date=2026-11-28", headers: bearer(token)

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body.fetch("done_log_entries").map { |entry| entry["text"] })
        .to eq(%w[First Second Third])
    end

    it "creates the caller's line for the day and answers 201 with its id and text" do
      post "/api/v1/done_log_entries",
           params: { done_log_entry: { date: "2026-11-28", text: "  Shipped  " } },
           headers: bearer(token_for),
           as: :json

      entry = DoneLogEntry.last
      expect(response).to have_http_status(:created)
      expect(response.parsed_body).to eq("done_log_entry" => { "id" => entry.id, "text" => "Shipped" })
      expect(entry).to have_attributes(user: user, date: Date.new(2026, 11, 28))
    end

    it "returns 401 unauthenticated with no token on POST, and creates nothing" do
      params = { done_log_entry: { date: "2026-11-28", text: "Milk" } }

      [ {}, bearer("this.is.notajwt") ].each do |headers|
        expect do
          post "/api/v1/done_log_entries", params: params, headers: headers, as: :json
        end.not_to change(DoneLogEntry, :count)

        expect_unauthenticated
      end
    end

    it "ignores user_id and id in the body and stores the line for the caller" do
      other = create(:user, username: "maria")

      post "/api/v1/done_log_entries",
           params: {
             user_id: other.id,
             done_log_entry: { date: "2026-11-28", text: "Mine", user_id: other.id, id: 999_999 }
           },
           headers: bearer(token_for),
           as: :json

      entry = DoneLogEntry.last
      expect(response).to have_http_status(:created)
      expect(entry.user).to eq(user)
      expect(entry.id).not_to eq(999_999)
      expect(other.done_log_entries).to be_empty
    end

    it "answers 422 validation_failed with the message for blank, over-long and multi-line text, and creates nothing" do
      headers = bearer(token_for)
      invalid = [
        [ "  ", "Text can't be blank." ],
        [ "a" * 201, "Text is too long (maximum is 200 characters)." ],
        [ "Morning\nwalk", "Text can't have a line break." ]
      ]

      expect do
        invalid.each do |text, message|
          post "/api/v1/done_log_entries",
               params: { done_log_entry: { date: "2026-11-28", text: text } },
               headers: headers,
               as: :json

          expect_error(:unprocessable_content, "validation_failed", message)
        end
      end.not_to change(DoneLogEntry, :count)
    end

    it "answers 400 bad_request when the body has no done_log_entry key or only unpermitted keys" do
      token = token_for
      bodies = [ {}, { text: "Milk" }, { done_log_entry: { user_id: 1 } }, { done_log_entry: "Milk" } ]

      expect do
        bodies.each do |body|
          post "/api/v1/done_log_entries", params: body, headers: bearer(token), as: :json

          expect_error(:bad_request, "bad_request", "Request body is malformed.")
        end
      end.not_to change(DoneLogEntry, :count)
    end

    it "answers 400 with the date message for a missing or unreal date, and creates nothing" do
      headers = bearer(token_for)
      bodies = [
        { text: "Milk" },
        { date: nil, text: "Milk" },
        { date: "2026-02-30", text: "Milk" },
        { date: "20261128", text: "Milk" },
        { date: "2026-11-5", text: "Milk" },
        { date: "1899-12-31", text: "Milk" },
        { date: 20_261_128, text: "Milk" }
      ]

      expect do
        bodies.each do |date_fields|
          post "/api/v1/done_log_entries",
               params: { done_log_entry: date_fields },
               headers: headers,
               as: :json

          expect_error(:bad_request, "bad_request", "Date must be a real date in the form YYYY-MM-DD.")
        end
      end.not_to change(DoneLogEntry, :count)
    end

    it "stores a line for a future day and for a day years back" do
      token = token_for

      [ "2031-01-01", "1950-06-15" ].each do |date|
        post "/api/v1/done_log_entries",
             params: { done_log_entry: { date: date, text: "Logged" } },
             headers: bearer(token),
             as: :json

        expect(response).to have_http_status(:created)
      end

      expect(user.done_log_entries.pluck(:date)).to include(Date.new(2031, 1, 1), Date.new(1950, 6, 15))
    end

    it "puts the line text in no Sentry event when the save fails" do
      text = "SENTINEL-done-log-8c15e7b3-do-not-report"
      token = token_for
      TelemetryHelpers.reset

      # A failure after the text is read is captured by Sentry; the text must not be in the event.
      allow_any_instance_of(DoneLogEntry).to receive(:save).and_raise(RuntimeError, "forced save failure")
      begin
        post "/api/v1/done_log_entries",
             params: { done_log_entry: { date: "2026-11-28", text: text } },
             headers: bearer(token),
             as: :json
      rescue RuntimeError
        # In the test environment Rails re-raises unrescued errors; Sentry's middleware has already captured it.
      end

      dumped = captured_sentry_events.map(&:to_h).inspect
      # Non-vacuous: it is our forced error.
      expect(dumped).to include("forced save failure")
      expect(dumped).not_to include(text)
    end
  end

  describe "PATCH /api/v1/done_log_entries/:id" do
    let(:entry) { create(:done_log_entry, user: user, date: Date.new(2026, 11, 28), text: "Milk") }

    it "returns 401 unauthenticated with no token on PATCH, and changes nothing" do
      params = { done_log_entry: { text: "Bread" } }

      [ {}, bearer("this.is.notajwt") ].each do |headers|
        patch "/api/v1/done_log_entries/#{entry.id}", params: params, headers: headers, as: :json

        expect_unauthenticated
        expect(entry.reload.text).to eq("Milk")
      end
    end

    it "answers 400 bad_request when the body has no done_log_entry key, and changes nothing" do
      headers = bearer(token_for)

      [ {}, { text: "Bread" } ].each do |body|
        patch "/api/v1/done_log_entries/#{entry.id}", params: body, headers: headers, as: :json

        expect_error(:bad_request, "bad_request", "Request body is malformed.")
        expect(entry.reload.text).to eq("Milk")
      end
    end

    it "changes the text of the caller's line, answers 200 with its id and text, and keeps its day and place" do
      first = create(:done_log_entry, user: user, date: Date.new(2026, 11, 28), text: "First")

      patch "/api/v1/done_log_entries/#{entry.id}",
            params: { done_log_entry: { text: "  Bread  " } },
            headers: bearer(token_for),
            as: :json

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body).to eq("done_log_entry" => { "id" => entry.id, "text" => "Bread" })
      expect(entry.reload.text).to eq("Bread")
      expect(entry.reload.date).to eq(Date.new(2026, 11, 28))
      expect(user.done_log_entries.for_date(Date.new(2026, 11, 28)).to_a).to eq([ first, entry ])
    end

    it "answers 422 with the message for blank or over-long text and leaves the line as it was" do
      headers = bearer(token_for)
      invalid = [
        [ "  ", "Text can't be blank." ],
        [ "a" * 201, "Text is too long (maximum is 200 characters)." ]
      ]

      invalid.each do |text, message|
        patch "/api/v1/done_log_entries/#{entry.id}",
              params: { done_log_entry: { text: text } },
              headers: headers,
              as: :json

        expect_error(:unprocessable_content, "validation_failed", message)
        expect(entry.reload.text).to eq("Milk")
      end
    end

    it "ignores user_id, date and id in the body, so a line cannot move day or owner" do
      other = create(:user, username: "maria")
      original_id = entry.id

      patch "/api/v1/done_log_entries/#{entry.id}",
            params: {
              user_id: other.id,
              done_log_entry: { text: "Bread", date: "2020-01-01", user_id: other.id, id: 999_999 }
            },
            headers: bearer(token_for),
            as: :json

      expect(response).to have_http_status(:ok)
      expect(entry.reload).to have_attributes(text: "Bread", date: Date.new(2026, 11, 28), user: user, id: original_id)
      expect(other.done_log_entries).to be_empty
    end

    it "answers the same 404 for another user's line, a missing one and a non-numeric id, and changes nothing" do
      theirs = create(:done_log_entry, user: create(:user), text: "Theirs")
      headers = bearer(token_for)
      params = { done_log_entry: { text: "Hacked" } }

      [ theirs.id, entry.id + 1000, "abc" ].each do |id|
        patch "/api/v1/done_log_entries/#{id}", params: params, headers: headers, as: :json

        expect_not_found
      end

      expect(theirs.reload.text).to eq("Theirs")
      expect(entry.reload.text).to eq("Milk")
    end
  end

  describe "DELETE /api/v1/done_log_entries/:id" do
    let!(:entry) { create(:done_log_entry, user: user, date: Date.new(2026, 11, 28), text: "Milk") }
    let!(:sibling) { create(:done_log_entry, user: user, date: Date.new(2026, 11, 28), text: "Bread") }

    it "deletes the caller's line, answers 204 with no body, and the line is gone from the day's list" do
      headers = bearer(token_for)

      delete "/api/v1/done_log_entries/#{entry.id}", headers: headers

      expect(response).to have_http_status(:no_content)
      expect(response.body).to be_empty
      expect(DoneLogEntry.exists?(entry.id)).to be(false)

      get "/api/v1/done_log_entries?date=2026-11-28", headers: headers

      expect(response.parsed_body).to eq("done_log_entries" => [ { "id" => sibling.id, "text" => "Bread" } ])
    end

    it "returns 401 unauthenticated with no token on DELETE, and deletes nothing" do
      [ {}, bearer("this.is.notajwt") ].each do |headers|
        expect do
          delete "/api/v1/done_log_entries/#{entry.id}", headers: headers
        end.not_to change(DoneLogEntry, :count)

        expect_unauthenticated
      end
    end

    it "answers the same 404 for another user's line, a missing one and a line already deleted, and deletes nothing" do
      theirs = create(:done_log_entry, user: create(:user), text: "Theirs")
      headers = bearer(token_for)

      delete "/api/v1/done_log_entries/#{entry.id}", headers: headers

      expect(response).to have_http_status(:no_content)

      [ theirs.id, entry.id + 1000, entry.id ].each do |id|
        delete "/api/v1/done_log_entries/#{id}", headers: headers

        expect_not_found
      end

      expect(DoneLogEntry.exists?(theirs.id)).to be(true)
    end
  end
end
