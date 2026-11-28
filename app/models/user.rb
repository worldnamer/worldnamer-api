class User < ApplicationRecord
  # database_authenticatable: bcrypt hashing and valid_password?.
  # jwt_authenticatable: verifies the access JWT (devise-jwt). The Null strategy keeps no denylist on purpose:
  # access tokens are revoked by their 15 minute lifetime (see specs/login-plan.md, section 2).
  devise :database_authenticatable, :jwt_authenticatable, jwt_revocation_strategy: Devise::JWT::RevocationStrategies::Null

  # One row per refresh token. delete_all because the rows have no callbacks, and the database cascades as well.
  has_many :refresh_tokens, dependent: :delete_all

  # Habits have no callbacks either; the foreign key cascades in the database as well. Completions hang off a habit,
  # so a deleted user's completions go through that cascade too.
  has_many :habits, dependent: :delete_all

  # Quotes have no callbacks either; the foreign key cascades in the database as well.
  has_many :quotes, dependent: :delete_all

  # Daily logs have no callbacks either; the foreign key cascades in the database as well.
  has_many :daily_logs, dependent: :delete_all

  # Done log entries have no callbacks either; the foreign key cascades in the database as well.
  has_many :done_log_entries, dependent: :delete_all

  # Lists have no callbacks either; the foreign key cascades in the database as well.
  has_many :task_lists, dependent: :delete_all

  # Recipes have no callbacks either; the foreign key cascades in the database as well. Ingredients hang off a recipe,
  # so a deleted user's ingredients go through that cascade too.
  has_many :recipes, dependent: :delete_all

  # At most one Google Calendar link. No callbacks on it; the foreign key cascades in the database as well.
  has_one :google_calendar_connection, dependent: :delete
  # At most one Google Calendar sign-in in progress. Same reasoning. The name predates YouTube; the YouTube sign-in is
  # youtube_oauth_state below.
  has_one :google_calendar_oauth_state, dependent: :delete

  # At most one YouTube link, separate from the Calendar's, and at most one YouTube sign-in in progress. No callbacks
  # on either; the foreign keys cascade in the database as well.
  has_one :youtube_connection, dependent: :delete
  has_one :youtube_oauth_state, dependent: :delete

  # The videos recorded from the user's chosen YouTube playlist. No callbacks on them; the foreign key cascades in the
  # database as well.
  has_many :videos, dependent: :delete_all

  # Devise lowercases and strips :username (case_insensitive_keys / strip_whitespace_keys in config/initializers/devise.rb)
  # before validation, so a plain uniqueness check is case-insensitive.
  validates :username, presence: true, uniqueness: true
end
