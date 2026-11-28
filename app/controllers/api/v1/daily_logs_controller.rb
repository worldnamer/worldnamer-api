module Api
  module V1
    # /api/v1/daily_logs/:date. The caller's own daily log for that day. GET of a day with no log answers 200 with blank
    # answers and creates no row, so reading never writes. PATCH saves answers, creating the row on the first save.
    class DailyLogsController < ApplicationController
      # Warden checks the Authorization: Bearer token. No only: list, so an action added later is protected by default.
      before_action :authenticate_user!
      before_action :set_date

      # Rails would copy top-level names into params[:daily_log] for JSON bodies. The body must name daily_log itself.
      wrap_parameters false

      # GET /api/v1/daily_logs/:date. Scoped to current_user, so another user's log is never found.
      def show
        daily_log = current_user.daily_logs.find_by(date: @date)
        render json: { daily_log: daily_log_json(daily_log) }
      end

      # PATCH /api/v1/daily_logs/:date. Creates the day's log on its first save. Only the answers sent change.
      def update
        changes = params.expect(daily_log: DailyLog::ANSWERS)
        # Find first, so a save to an existing day is one SELECT. create_or_find_by inserts and falls back to a
        # find on the unique index, so two first saves at once end on one row instead of raising.
        daily_log = current_user.daily_logs.find_by(date: @date) || current_user.daily_logs.create_or_find_by!(date: @date)
        # update writes only the columns that changed, so saves of different answers at the same time do not overwrite each other.
        if daily_log.update(changes)
          render json: { daily_log: daily_log_json(daily_log) }
        else
          render_error "validation_failed", "#{daily_log.errors.full_messages.first}.", :unprocessable_content
        end
      end

      private

      def set_date
        @date = IsoDate.parse(params[:date])
        render_error "bad_request", "Date must be a real date in the form YYYY-MM-DD.", :bad_request unless @date
      end

      # Every answer is always present. A day with no row shows empty strings.
      def daily_log_json(daily_log)
        answers = DailyLog::ANSWERS.to_h { |answer| [ answer, daily_log ? daily_log.public_send(answer) : "" ] }
        { date: @date.iso8601 }.merge(answers)
      end
    end
  end
end
