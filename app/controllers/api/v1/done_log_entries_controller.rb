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

      # POST /api/v1/done_log_entries. The line is built through the caller, so it always belongs to current_user, and
      # params.expect permits only text and date: id and user_id in the body are dropped. Text is stripped on assignment.
      def create
        changes = params.expect(done_log_entry: [ :text, :date ])
        date = IsoDate.parse(changes[:date])
        unless date
          render_error "bad_request", "Date must be a real date in the form YYYY-MM-DD.", :bad_request
          return
        end

        entry = current_user.done_log_entries.build(changes.merge(date: date))
        if entry.save
          render json: { done_log_entry: entry_json(entry) }, status: :created
        else
          render_error "validation_failed", "#{entry.errors.full_messages.first}.", :unprocessable_content
        end
      end

      # PATCH /api/v1/done_log_entries/:id. The line is found through the caller, so someone else's line or a missing one
      # gets the same 404. That lookup runs before the body is read. Only text is permitted: id, user_id and date in the
      # body are dropped, so a line keeps its day and its place.
      def update
        entry = current_user.done_log_entries.find(params[:id])
        changes = params.expect(done_log_entry: [ :text ])
        if entry.update(changes)
          render json: { done_log_entry: entry_json(entry) }
        else
          render_error "validation_failed", "#{entry.errors.full_messages.first}.", :unprocessable_content
        end
      end

      # DELETE /api/v1/done_log_entries/:id. The line is found through the caller, so someone else's line, a missing one
      # or a non-numeric id all get the same 404. The request body is never read.
      def destroy
        current_user.done_log_entries.find(params[:id]).destroy!
        head :no_content
      end

      private

      # Only id and text leave the API: user_id, date and the timestamps stay inside.
      def entry_json(entry)
        { id: entry.id, text: entry.text }
      end
    end
  end
end
