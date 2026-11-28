module Api
  module V1
    # GET /api/v1/daily_logs/:date. The caller's own daily log for that day. A day with no log answers 200 with blank
    # answers and creates no row, so reading never writes.
    class DailyLogsController < ApplicationController
      # Warden checks the Authorization: Bearer token. No only: list, so an action added later is protected by default.
      before_action :authenticate_user!
      before_action :set_date

      # Rails would copy a top-level name into params[:daily_log] for JSON bodies. Nothing reads a body here.
      wrap_parameters false

      # GET /api/v1/daily_logs/:date. Scoped to current_user, so another user's log is never found.
      def show
        daily_log = current_user.daily_logs.find_by(date: @date)
        render json: { daily_log: daily_log_json(daily_log) }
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
