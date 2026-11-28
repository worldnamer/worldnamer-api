require "rails_helper"

# A done log line's text is personal writing. It must reach neither the Rails log nor the OpenTelemetry spans.
RSpec.describe "Done log leak checks", type: :request do
  let!(:user) { create(:user, username: "john", password: "correct horse battery") }

  it "keeps line text out of the request log and spans on POST and PATCH" do
    login(username: "john", password: "correct horse battery")
    token = JSON.parse(response.body).fetch("access_token")

    created_text = "leak-text-5b1e"
    edited_text = "leak-edit-5b1e"

    created_log = request_logging do
      post "/api/v1/done_log_entries",
           params: { done_log_entry: { date: "2026-11-28", text: created_text } },
           headers: bearer(token), as: :json
    end

    expect(response).to have_http_status(:created)
    created_path = "/api/v1/done_log_entries"

    # Non-vacuous: the request really was logged, with its parameters filtered.
    expect(created_log).to include("Parameters:")
    expect(created_log).to include("[FILTERED]")
    expect(created_log).to include(created_path)
    # Only the Parameters line is checked: at debug level the SQL lines show the text column by design.
    expect(created_log.lines.grep(/Parameters:/).join).not_to include(created_text)

    entry = DoneLogEntry.last
    edited_path = "/api/v1/done_log_entries/#{entry.id}"

    edited_log = request_logging do
      patch edited_path, params: { done_log_entry: { text: edited_text } }, headers: bearer(token), as: :json
    end

    expect(response).to have_http_status(:ok)

    # Non-vacuous: the request really was logged, with its parameters filtered.
    expect(edited_log).to include("Parameters:")
    expect(edited_log).to include("[FILTERED]")
    expect(edited_log).to include(edited_path)
    # Only the Parameters line is checked, for the same reason as the POST above.
    expect(edited_log.lines.grep(/Parameters:/).join).not_to include(edited_text)

    spans = captured_spans
    # Non-vacuous: the requests were traced.
    expect(spans).not_to be_empty
    expect(dump_spans(spans)).to include(created_path)
    expect(dump_spans(spans)).to include(edited_path)
    expect_none_of([ created_text, edited_text ], dump_spans(spans))
  end
end
