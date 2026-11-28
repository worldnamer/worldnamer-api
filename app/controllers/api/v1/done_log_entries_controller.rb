module Api
  module V1
    # /api/v1/done_log_entries. The caller's own done log lines only.
    class DoneLogEntriesController < ApplicationController
      # Warden checks the Authorization: Bearer token. No only: list, so an action added later is protected by default.
      before_action :authenticate_user!

      # The body must name done_log_entry itself, so top-level keys are not copied into params.
      wrap_parameters false

      # GET /api/v1/done_log_entries?date=YYYY-MM-DD.
      def index
        date = IsoDate.parse(params[:date])
        unless date
          render_error "bad_request", "Date must be a real date in the form YYYY-MM-DD.", :bad_request
          return
        end

        entries = current_user.done_log_entries.for_date(date)
        render json: { done_log_entries: entries.map { |entry| { id: entry.id, text: entry.text } } }
      end
    end
  end
end
