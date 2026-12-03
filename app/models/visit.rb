class Visit < ApplicationRecord
  scope :per_minute_last_hour, -> {
    where(created_at: 1.hour.ago..)
      .group(Arel.sql("date_trunc('minute', created_at)"))
      .order(Arel.sql("date_trunc('minute', created_at) DESC"))
      .limit(5)
  }
end
